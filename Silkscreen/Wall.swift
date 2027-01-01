import ARKit
import AVFoundation
import SwiftUI
import UIKit

/// The full-resolution sheet is immutable. Only a preview texture changes when a finish changes.
/// Moving the print and changing its size use transforms in both the room and AR.
struct WallView: View {
    let image: UIImage
    private let initialSettings: WallSettings?
    private let save: (WallSettings) -> Void

    init(image: UIImage, settings: WallSettings? = nil, onChange: @escaping (WallSettings) -> Void = { _ in }) {
        self.image = image
        initialSettings = settings
        save = onChange
        let restored = settings ?? WallSettings()
        _finish = State(initialValue: restored.finish)
        _height = State(initialValue: max(20, min(90, restored.height)))
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var finish = WallFinish()
    @State private var mounted: WallMount?
    @State private var height: CGFloat = 65
    @State private var arMode = false
    @State private var message = ""
    @State private var alertText: String?
    @State private var preparing = false
    @State private var sharing: WallShare?
    @State private var requestingCamera = false
    @State private var capture = WallCapture()
    @State private var capturing = false

    private var accent: Color {
        Color(red: 200.0 / 255, green: 71.0 / 255, blue: 67.0 / 255)
    }

    var body: some View {
        ZStack {
            Color(white: 0.94).ignoresSafeArea()
            if arMode, let mounted {
                WallCamera(mounted: mounted, height: $height, instruction: $message, capture: capture) { reason in
                    arMode = false
                    alertText = reason
                }
                .ignoresSafeArea()
                .accessibilityLabel("Wall in augmented reality")
            }
            VStack(spacing: 0) {
                bar.zIndex(1)
                if arMode {
                    Spacer(minLength: 4)
                    if !message.isEmpty {
                        Text(message).font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18).padding(.vertical, 12)
                            .glassEffect(in: .rect(cornerRadius: 22))
                            .padding(.bottom, 12)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                } else {
                    WallPreview(image: image, mounted: mounted, height: $height)
                }
                tools.zIndex(1)
            }
        }
        .fontDesign(.rounded)
        .preferredColorScheme(.light)
        .tint(accent)
        .onChange(of: WallSettings(finish: finish, height: height), initial: true) { old, new in
            if old != new || initialSettings == nil { save(new) }
        }
        .task(id: finish) {
            let style = finish
            guard let sheet = image.cgImage else { return }
            let preview = await Task.detached(priority: .userInitiated) {
                style.render(sheet, pixels: 1920)
            }.value
            guard !Task.isCancelled else { return }
            guard let preview else {
                alertText = "The frame couldn’t be rendered. Try a different finish."
                return
            }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.21)) {
                mounted = WallMount(texture: preview, finish: style)
            }
        }
        .alert(
            "Wall preview",
            isPresented: Binding(
                get: { alertText != nil },
                set: {
                    if !$0 { alertText = nil }
                })
        ) {
            Button("OK") { alertText = nil }
        } message: {
            Text(alertText ?? "")
        }
        .sheet(item: $sharing) { share in
            WallShareSheet(share: share).preferredColorScheme(.light)
        }
    }

    private var bar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 32, height: 32)
            }
            .buttonBorderShape(.circle)
            .buttonStyle(.glass)
            .tint(.primary)
            .accessibilityLabel("Close wall preview")
            Spacer(minLength: 3)
            Button(action: switchMode) {
                ViewThatFits(in: .horizontal) {
                    Label(arMode ? "Studio wall" : "View in AR", systemImage: arMode ? "photo.artframe" : "arkit")
                        .fixedSize()
                    Image(systemName: arMode ? "photo.artframe" : "arkit").frame(width: 28)
                }.frame(minHeight: 30)
            }
            .buttonStyle(.glass)
            .tint(.primary)
            .accessibilityLabel(arMode ? "Show studio wall" : "View in augmented reality")
            .disabled(mounted == nil || requestingCamera)
            Spacer(minLength: 3)
            if arMode {
                Button(action: snapshot) {
                    Group {
                        if capturing { ProgressView() }
                        else { Image(systemName: "camera.fill") }
                    }
                    .frame(width: 32, height: 32)
                }
                .buttonBorderShape(.circle)
                .buttonStyle(.glass)
                .tint(.primary)
                .accessibilityLabel("Capture and share AR photo")
                .accessibilityHint("Hang a print on a wall first.")
                .disabled(!capture.placed || capture.renderedFinish != finish || capturing || preparing)
            }
            Button(action: export) {
                Group {
                    if preparing {
                        ProgressView().tint(.primary)
                    } else {
                        ViewThatFits(in: .horizontal) {
                            Label("Share", systemImage: "square.and.arrow.up").fixedSize()
                            Image(systemName: "square.and.arrow.up").frame(width: 26)
                        }
                    }
                }.frame(minHeight: 30)
            }
            .buttonStyle(.glassProminent)
            .tint(accent)
            .foregroundStyle(.white)
            .disabled(preparing || capturing)
            .accessibilityLabel("Share framed print")
        }
        .font(.headline)
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 4)
    }

    private var tools: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                finishes.fixedSize()
                scaleControl.frame(minWidth: 282, maxWidth: 358)
            }
            VStack(spacing: 8) {
                finishes
                scaleControl.frame(maxWidth: 370)
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
    }

    private var finishes: some View {
        HStack(spacing: 1) {
            ForEach(WallFrame.allCases, id: \.self) { style in
                Button {
                    finish.frame = style
                } label: {
                    WallSample(style: style, selected: finish.frame == style)
                }
                .accessibilityLabel(style.rawValue)
                .accessibilityAddTraits(finish.frame == style ? .isSelected : [])
            }
            Divider().frame(height: 24).padding(.horizontal, 5)
            Button {
                finish.mat.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: finish.mat && finish.frame != .paper ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(finish.mat && finish.frame != .paper ? accent : .secondary)
                    ViewThatFits(in: .horizontal) {
                        Text("Mat").fixedSize()
                        EmptyView()
                    }
                }
                .padding(.horizontal, 6)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .disabled(finish.frame == .paper)
            .accessibilityLabel("Mat board")
            .accessibilityValue(finish.mat && finish.frame != .paper ? "On" : "Off")
        }
        .font(.body.weight(.semibold))
        .buttonStyle(WallPress())
        .padding(6)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    private var scaleControl: some View {
        HStack(spacing: 14) {
            Slider(value: $height, in: 20...90, step: 1)
                .accessibilityLabel("Print size, height")
                .accessibilityValue("\(Int(height)) centimeters")
            VStack(alignment: .leading, spacing: 0) {
                Text("Size").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text("\(height * 0.8, format: .number.precision(.fractionLength(0...1))) × \(Int(height)) cm")
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(minWidth: 105, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 18).padding(.vertical, 6)
        .glassEffect(in: .capsule)
    }

    private func switchMode() {
        if arMode {
            arMode = false
            return
        }
        guard ARWorldTrackingConfiguration.isSupported else {
            alertText =
                "Use a compatible iPad to place this print in your room. You can still change the frame and size on the studio wall."
            return
        }
        requestingCamera = true
        Task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            requestingCamera = false
            if allowed {
                capture = WallCapture()
                message = "Move iPad slowly, then tap a wall to hang your print."
                arMode = true
            } else {
                alertText =
                    "To hang a print in your room, allow camera access for Silkscreen in Settings. The studio wall works without the camera."
            }
        }
    }

    private func snapshot() {
        guard capture.placed, capture.renderedFinish == finish, !capturing else { return }
        capturing = true
        let session = capture
        session.takePhoto { photo in
            capturing = false
            guard arMode, capture === session else { return }
            guard let photo else {
                alertText = "The camera couldn’t capture this view. Keep the print in sight and try again."
                return
            }
            sharing = WallShare(content: .snapshot(photo))
        }
    }

    private func export() {
        guard let source = image.cgImage else {
            alertText = "The sheet couldn’t be read. Open the print again."
            return
        }
        let selected = finish
        preparing = true
        Task {
            defer { preparing = false }
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let url = directory.appending(path: "Silkscreen – \(selected.frame.rawValue).png")
                    try selected.writePNG(source, to: url)
                    return url
                }.value
                sharing = WallShare(content: .printFile(url))
            } catch {
                alertText = "Couldn’t export the print. Check free space and try again."
            }
        }
    }
}

struct WallMount {
    let texture: CGImage
    let finish: WallFinish
}

private struct WallPreview: View {
    let image: UIImage
    let mounted: WallMount?
    @Binding var height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var shift = CGSize.zero
    @State private var location = CGPoint(x: 0.5, y: 0.5)
    @State private var startHeight: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let style = mounted?.finish ?? WallFinish(frame: .paper)
            let room = WallRoomLayout(stage: size)
            let scale = room.pointsPerCentimeter * height
            let w = style.width * scale
            let h = style.height * scale
            let dx = max(0, room.hangingArea.width - w)
            let dy = max(0, room.hangingArea.height - h)
            let x = min(dx, max(0, dx * location.x + shift.width))
            let y = min(dy, max(0, dy * location.y + shift.height))
            ZStack(alignment: .topLeading) {
                Color.clear
                Group {
                    if let mounted {
                        Image(decorative: mounted.texture, scale: 1).resizable()
                            .interpolation(.high)
                            .id(mounted.finish.frame.rawValue + String(mounted.finish.mat))
                            .transition(.opacity)
                    } else {
                        Image(uiImage: image).resizable()
                    }
                }
                .frame(width: w, height: h)
                .overlay(Rectangle().strokeBorder(.black.opacity(0.16), lineWidth: 0.65))
                .shadow(
                    color: .black.opacity(0.23), radius: max(0.6, style.depth * scale * 0.26),
                    x: style.depth * scale * 0.21, y: style.depth * scale * 0.39
                )
                .shadow(
                    color: .brown.opacity(0.24), radius: style.depth * scale * 1.2,
                    x: style.depth * scale * 0.66, y: style.depth * scale * 0.81
                )
                .offset(x: room.hangingArea.minX + x, y: room.hangingArea.minY + y)
            }
            .background {
                Image("StudioWall")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: room.photo.width, height: room.photo.height)
                    .offset(y: room.photo.midY - size.height / 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture().updating($shift) { value, offset, _ in
                    offset = value.translation
                }.onEnded { value in
                    location.x = min(1, max(0, location.x + value.translation.width / max(1, dx)))
                    location.y = min(1, max(0, location.y + value.translation.height / max(1, dy)))
                }
            )
            .simultaneousGesture(
                MagnifyGesture().onChanged { value in
                    if startHeight == nil { startHeight = height }
                    height = min(90, max(20, ((startHeight ?? height) * value.magnification).rounded()))
                }.onEnded { _ in startHeight = nil }
            )
            .onTapGesture(count: 2) {
                withAnimation(reduceMotion ? nil : .snappy) { location = CGPoint(x: 0.5, y: 0.5) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Print on the studio wall")
            .accessibilityValue(style.frame.rawValue)
            .accessibilityAction(named: "Center print") { location = CGPoint(x: 0.5, y: 0.5) }
            .accessibilityAction(named: "Move left") { location.x = max(0, location.x - 0.1) }
            .accessibilityAction(named: "Move right") { location.x = min(1, location.x + 0.1) }
            .accessibilityAction(named: "Move up") { location.y = max(0, location.y - 0.1) }
            .accessibilityAction(named: "Move down") { location.y = min(1, location.y + 0.1) }
        }
    }
}

private struct WallPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

private struct WallSample: View {
    let style: WallFrame
    let selected: Bool
    var body: some View {
        ZStack {
            if style == .paper {
                Image(systemName: "rectangle.portrait.dashed").font(.title2)
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(cgColor: style.tone).gradient)
                    .frame(width: 22, height: 26)
                    .overlay(Rectangle().fill(Color(white: 0.95)).frame(width: 12, height: 16))
                    .shadow(color: .black.opacity(0.28), radius: 1.2, y: 1)
            }
            if selected {
                Circle().stroke(.tint, lineWidth: 2).padding(2)
            }
        }.frame(width: 44, height: 44).contentShape(Rectangle())
    }
}

private struct WallShare: Identifiable {
    enum Content {
        case printFile(URL)
        case snapshot(UIImage)
    }
    let content: Content
    let id = UUID()
}

private struct WallShareSheet: UIViewControllerRepresentable {
    let share: WallShare
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller: UIActivityViewController
        switch share.content {
        case .printFile(let url):
            controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            controller.completionWithItemsHandler = { _, _, _, _ in
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
        case .snapshot(let photo):
            controller = UIActivityViewController(activityItems: [photo], applicationActivities: nil)
        }
        controller.overrideUserInterfaceStyle = .light
        return controller
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
