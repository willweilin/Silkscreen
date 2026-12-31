import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

// scale and pan are relative to the fitted film, so rotating the iPad keeps
// the same point in the middle. None of these values are stored on a stencil.
nonisolated struct FilmViewport: Equatable {
    var scale: CGFloat = 1
    var pan = CGPoint.zero

    func filmPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: 0.5 + (point.x - 0.5 - pan.x) / scale, y: 0.5 + (point.y - 0.5 - pan.y) / scale)
    }

    func moving(from start: CGPoint, to centre: CGPoint, ratio: CGFloat) -> Self {
        let next = max(1, min(8, scale * ratio))
        let limit = (next - 1) / 2
        let anchor = filmPoint(start)
        func shift(_ x: CGFloat, _ a: CGFloat) -> CGFloat {
            min(limit, max(-limit, x - 0.5 - (a - 0.5) * next))
        }
        return Self(scale: next, pan: CGPoint(x: shift(centre.x, anchor.x), y: shift(centre.y, anchor.y)))
    }
}

nonisolated struct FilmReference: Codable, Sendable {
    var id = UUID()
    var opacity: Double = 0.45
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

struct ReferenceButton: View {
    @Bindable var studio: Studio
    let compact: Bool
    @State private var open = false
    var body: some View {
        Group {
            if compact {
                GlassIcon("Reference", "photo", selected: studio.work.reference != nil) { open = true }
            } else {
                Button {
                    open = true
                } label: {
                    Label("Reference", systemImage: studio.work.reference == nil ? "photo" : "photo.fill")
                }.printButton()
            }
        }
        .popover(isPresented: $open) {
            ReferencePanel(studio: studio)
                .presentationCompactAdaptation(.popover)
        }
    }
}

private struct ReferencePanel: View {
    @Bindable var studio: Studio
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var files = false
    @State private var busy = false
    @State private var failed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Reference").font(.title3.bold())
                Spacer()
                GlassIcon("Done", "checkmark") { dismiss() }
            }
            Text("Trace on the film above your image. Only the black ink makes a stencil.")
                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let ref = studio.work.reference {
                HStack {
                    Text("Opacity")
                    Spacer()
                    Text(ref.opacity, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                }
                Slider(
                    value: Binding(
                        get: { studio.work.reference?.opacity ?? 0 },
                        set: { value in
                            studio.work.reference?.opacity = value
                            studio.save()
                        }), in: 0...1
                )
                .accessibilityLabel("Reference opacity")
            }
            HStack {
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Photos", systemImage: "photo")
                }.printButton(primary: true)
                Button {
                    files = true
                } label: {
                    Label("Files", systemImage: "folder")
                }.printButton()
            }.disabled(busy)
            if busy { ProgressView() }
            if failed { Text("This image couldn’t be opened. Try another file.").font(.footnote) }
            if studio.work.reference != nil {
                Button("Remove reference") {
                    studio.setReference(nil)
                    dismiss()
                }.printButton().disabled(busy)
            }
        }
        .padding(20).frame(idealWidth: 320)
        .fontDesign(.rounded).tint(.studioRed)
        .onChange(of: photo) { _, item in
            guard let item else { return }
            load {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return try FilmReference(data)
            }
        }
        .fileImporter(isPresented: $files, allowedContentTypes: [.image]) { result in
            load {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                return try FilmReference(Data(contentsOf: url, options: .mappedIfSafe))
            }
        }
    }
    private func load(_ read: @escaping @Sendable () async throws -> FilmReference) {
        busy = true
        failed = false
        let id = studio.work.id
        Task {
            defer {
                busy = false
                photo = nil
            }
            do {
                var ref = try await Task.detached(priority: .userInitiated) { try await read() }.value
                guard studio.work.id == id, studio.stage == .draw, studio.page == .bench else { return }
                ref.opacity = studio.work.reference?.opacity ?? ref.opacity
                studio.setReference(ref)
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
            HStack(spacing: 5) {
                ForEach(DrawingTool.allCases, id: \.self) { t in
                    GlassIcon(t.rawValue, t.icon, selected: studio.tool == t) { studio.tool = t }
                }
            }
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
            .opacity(studio.tool == .shape ? 0 : 1)
            .allowsHitTesting(studio.tool != .shape)
            .accessibilityHidden(studio.tool == .shape)
        }.onDisappear { studio.previewNib = false }
    }
}

// Render at viewport resolution, even at 8×. A separate transparency layer
// keeps the eraser local to the ink, including when tracing over a photo.
struct FilmInk: View, Animatable, Equatable {
    var film: Film?
    var revision: CGImage?
    var draft: Mark?
    // A new mask accompanies each committed change. Reuse the vector layer
    // while a Pencil sample changes only the active path.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.draft == rhs.draft && lhs.revision === rhs.revision
            && lhs.width == rhs.width && lhs.zoom == rhs.zoom && lhs.shift == rhs.shift
    }
    let width: CGFloat
    var zoom: CGFloat
    var shift: CGPoint

    var animatableData: AnimatablePair<CGFloat, CGPoint.AnimatableData> {
        get { .init(zoom, shift.animatableData) }
        set {
            zoom = newValue.first
            shift.animatableData = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            context.drawLayer { layer in
                layer.withCGContext { c in
                    c.translateBy(x: size.width / 2 + shift.x * width, y: size.height / 2 + shift.y * width * 1.25)
                    c.scaleBy(x: width * zoom, y: width * zoom * 1.25)
                    c.translateBy(x: -0.5, y: -0.5)
                    c.clip(to: CGRect(x: 0, y: 0, width: 1, height: 1))
                    if let film {
                        film.paint(c)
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
