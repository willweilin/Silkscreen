import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

// scale and pan are relative to the fitted film, so rotating the iPad keeps
// the same point in the middle. None of these values are stored on a stencil.
nonisolated struct FilmViewport: Equatable, Codable {
    var scale: CGFloat = 1
    var pan = CGPoint.zero
    var rotation: CGFloat = 0

    // Touch positions are normalized per axis, rotations are in physical sheet units.
    static func rotate(_ p: CGPoint, by radians: CGFloat) -> CGPoint {
        let c = cos(radians)
        let s = sin(radians)
        return CGPoint(x: p.x * c - p.y * 1.25 * s, y: p.x * s / 1.25 + p.y * c)
    }
    func filmPoint(_ point: CGPoint) -> CGPoint {
        let q = Self.rotate(CGPoint(x: point.x - 0.5 - pan.x, y: point.y - 0.5 - pan.y), by: -rotation)
        return CGPoint(x: 0.5 + q.x / scale, y: 0.5 + q.y / scale)
    }
    func screenPoint(_ point: CGPoint) -> CGPoint {
        let q = Self.rotate(CGPoint(x: point.x - 0.5, y: point.y - 0.5), by: rotation)
        return CGPoint(x: pan.x + q.x * scale, y: pan.y + q.y * scale)
    }

    func moving(
        from start: CGPoint, to centre: CGPoint, ratio: CGFloat, angle: CGFloat = 0,
        space: CGSize = .init(width: 1, height: 1), reference: Bool = false
    ) -> Self {
        let turn = rotation + angle
        let c = abs(cos(turn))
        let s = abs(sin(turn))
        let box = CGSize(width: c + 1.25 * s, height: c + s / 1.25)
        let next = min(reference ? 12 : 5, max(reference ? 0.06 : 0.26, scale * ratio))
        let anchor = filmPoint(start)
        let q = Self.rotate(.init(x: anchor.x - 0.5, y: anchor.y - 0.5), by: turn)
        func shift(_ x: CGFloat, _ a: CGFloat, _ span: CGFloat, _ available: CGFloat) -> CGFloat {
            let limit =
                reference
                ? (0.48 + next * 0.45) : max(0, (span * next + available) / 2 - min(0.34, span * next * 0.74))
            return min(limit, max(-limit, x - 0.5 - a * next))
        }
        return Self(
            scale: next,
            pan: CGPoint(
                x: shift(centre.x, q.x, box.width, space.width),
                y: shift(centre.y, q.y, box.height, space.height)), rotation: turn)
    }
}

nonisolated struct FilmReference: Codable, Sendable {
    var id = UUID()
    var opacity: Double = 0.45
    var placement: FilmViewport?
    private let data: Data

    init(_ sourceData: Data) throws {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2560,
        ]
        guard let source = CGImageSourceCreateWithData(sourceData as CFData, nil),
            let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw CocoaError(.fileReadCorruptFile) }
        // Re-encode only the oriented pixels. Keep transparent illustrations transparent.
        let alpha = ![CGImageAlphaInfo.none, .noneSkipFirst, .noneSkipLast].contains(thumbnail.alphaInfo)
        let output = NSMutableData()
        let type = alpha ? UTType.png : UTType.jpeg
        guard let target = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(
            target, thumbnail, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw CocoaError(.fileWriteUnknown) }
        data = output as Data
    }

    var image: CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

struct ReferenceTools: View {
    @Bindable var studio: Studio
    let vertical: Bool
    let compact: Bool
    @State private var busy = false
    var body: some View {
        let narrow = compact && !vertical
        let layout =
            vertical || narrow ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            if let ref = studio.work.reference {
                VStack(spacing: 5) {
                    HStack {
                        Text("Opacity")
                        Spacer()
                        Text(ref.opacity, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                    }.font(.subheadline.weight(.semibold))
                    Slider(
                        value: Binding(
                            get: { studio.work.reference?.opacity ?? 0 },
                            set: { studio.work.reference?.opacity = $0 }), in: 0...1
                    )
                    .accessibilityLabel("Reference opacity")
                }.frame(width: 164)
            }
            if narrow {
                HStack(spacing: 10) {
                    ReferencePicker(studio: studio, busy: $busy).labelStyle(.iconOnly)
                    GlassIcon("Remove reference", "trash") { studio.finishReference(remove: true) }
                        .disabled(busy)
                    Button("Done") { studio.finishReference() }.printButton(primary: true).disabled(busy)
                }
            } else {
                ReferencePicker(studio: studio, busy: $busy)
                VStack(spacing: 10) {
                    if studio.work.reference != nil {
                        Button {
                            studio.finishReference(remove: true)
                        } label: {
                            Label("Remove", systemImage: "trash")
                        }.printButton().accessibilityLabel("Remove reference")
                    }
                    Button("Done") { studio.finishReference() }.printButton(primary: true)
                }.disabled(busy)
            }
        }
    }
}

// The first selection goes directly to Photos. Reopen Image to edit its placement.
struct ReferencePicker: View {
    @Bindable var studio: Studio
    @Binding var busy: Bool
    @State private var photo: PhotosPickerItem?
    @State private var failed = false
    var body: some View {
        let title = studio.work.reference == nil ? "Image" : "Replace image"
        VStack(spacing: 10) {
            PhotosPicker(selection: $photo, matching: .images) {
                Label(title, systemImage: "photo")
            }.printButton().disabled(busy).accessibilityLabel(title)
            if busy { ProgressView() }
            if failed { Text("Try another image.").font(.footnote) }
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            load {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return try FilmReference(data)
            }
        }
    }
    private func load(_ read: @escaping @Sendable () async throws -> FilmReference) {
        busy = true
        failed = false
        let id = studio.work.id
        let source = studio.work.reference?.id
        Task {
            defer {
                busy = false
                photo = nil
            }
            do {
                var ref = try await Task.detached(priority: .userInitiated) { try await read() }.value
                guard studio.work.id == id, studio.stage == .draw, studio.page == .bench,
                    source == studio.work.reference?.id, source == nil || studio.editingReference
                else { return }
                if !studio.editingReference { studio.editReference() }
                ref.opacity = studio.work.reference?.opacity ?? ref.opacity
                studio.work.reference = ref
                studio.refreshReference()
            } catch { failed = true }
        }
    }
}

struct DrawingTools: View {
    @Bindable var studio: Studio
    let compact: Bool
    var body: some View {
        let erase = studio.tool == .eraser
        VStack(spacing: 6) {
            GlassEffectContainer(spacing: 9) {
                HStack(spacing: 12) {
                    ForEach(DrawingTool.allCases, id: \.self) { t in
                        GlassIcon(t.rawValue, t.icon, selected: studio.tool == t) { studio.tool = t }
                    }
                }
            }
            if studio.tool == .fill {
                Text("Tap inside an outline").font(.footnote.weight(.semibold)).frame(height: 36)
            } else {
                HStack(spacing: 6) {
                    ZStack {
                        Circle().fill(.white).strokeBorder(.black.opacity(0.14))
                        Circle().fill(erase ? Color.white : Color.graphite)
                            .strokeBorder(erase ? Color.graphite : .clear, lineWidth: 1.3)
                            .frame(width: studio.nibWidth * 260, height: studio.nibWidth * 260)
                    }.frame(width: 36, height: 36).accessibilityHidden(true)
                    Slider(
                        value: erase ? $studio.eraserWidth : $studio.penWidth,
                        in: erase ? 0.003...0.12 : 0.002...0.078,
                        onEditingChanged: { studio.previewNib = $0 }
                    )
                    .accessibilityLabel(erase ? "Eraser width" : "Pen width")
                    .frame(width: compact ? 103 : 132)
                }

            }
        }.onDisappear { studio.previewNib = false }
    }
}

// Only the in-progress stroke is evaluated in view space. A separate transparency layer
// keeps the eraser local to the ink, including when tracing over a photo.
struct FilmInk: View, Animatable, Equatable {
    var film: Film?
    var revision: CGImage?
    var draft: Mark?
    // Cache committed pixels while Pencil samples change the preview.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.draft == rhs.draft && lhs.revision === rhs.revision
            && lhs.width == rhs.width && lhs.zoom == rhs.zoom && lhs.shift == rhs.shift
            && lhs.rotation == rhs.rotation
    }
    let width: CGFloat
    var zoom: CGFloat
    var shift: CGPoint
    var rotation: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGPoint.AnimatableData> {
        get { .init(.init(zoom, rotation), shift.animatableData) }
        set {
            zoom = newValue.first.first
            rotation = newValue.first.second
            shift.animatableData = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            context.drawLayer { layer in
                layer.withCGContext { c in
                    c.translateBy(x: size.width / 2 + shift.x * width, y: size.height / 2 + shift.y * width * 1.25)
                    c.rotate(by: rotation)
                    c.scaleBy(x: width * zoom, y: width * zoom * 1.25)
                    c.translateBy(x: -0.5, y: -0.5)
                    c.clip(to: CGRect(x: 0, y: 0, width: 1, height: 1))
                    if let film {
                        if film.raster != nil, let mask = revision {
                            c.setFillColor(gray: 0.055, alpha: 1)
                            PixelFilm.draw(mask, in: c)
                        } else {
                            film.paint(c)
                        }
                    } else if let draft {
                        c.setFillColor(gray: 0.055, alpha: 1)
                        c.setStrokeColor(gray: 0.055, alpha: 1)
                        draft.draw(c, preview: true)
                    }
                }
            }
        }.allowsHitTesting(false)
    }
}
