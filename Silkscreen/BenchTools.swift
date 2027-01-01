import SwiftUI

struct MotionCue: View {
    enum Direction: String { case up, left, right }
    let title: String
    let direction: Direction
    @State private var moving = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    init(_ title: String, direction: Direction) {
        self.title = title
        self.direction = direction
    }
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "chevron." + direction.rawValue)
                .offset(
                    x: moving && !reduced ? (direction == .left ? -4 : direction == .right ? 4 : 0) : 0,
                    y: moving && !reduced && direction == .up ? -4 : 0)
            Text(title)
        }
        .font(.subheadline.bold()).lineLimit(1).padding(.horizontal, 15).frame(height: 36)
        .glassEffect(.regular, in: .capsule)
        .allowsHitTesting(false).accessibilityHidden(true)
        .onAppear {
            if !reduced {
                withAnimation(.easeInOut(duration: 0.64).repeatCount(8, autoreverses: true)) { moving = true }
            }
        }
    }
}

struct HoseDock: View {
    @Bindable var studio: Studio
    @GestureState private var dragging = false
    @State private var ownsDrag = false
    let vertical: Bool
    let size: CGFloat
    var body: some View {
        let h = max(44, size)
        HStack(spacing: 8) {
            SprayHead().frame(width: h / 2.4, height: h)
                .rotationEffect(.degrees(studio.lefty ? 18 : -18))
                .frame(width: max(h / 1.45, 56), height: h + 8)
                .contentShape(Rectangle())
                .highPriorityGesture(
                    DragGesture(minimumDistance: 3, coordinateSpace: .named("bench"))
                        .updating($dragging) { _, active, _ in active = true }
                        .onChanged {
                            ownsDrag = true
                            studio.sprayFromDock($0.location, finished: false)
                        }
                        .onEnded {
                            ownsDrag = false
                            studio.sprayFromDock($0.location, finished: true)
                        }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Rinse hose").accessibilityIdentifier("hose")
                .accessibilityAction { studio.activateSurface() }
        }.overlay(alignment: .top) {
            if studio.guided && studio.work.press.washProgress < 0.01 {
                MotionCue("Rinse", direction: vertical ? (studio.lefty ? .right : .left) : .up)
                    .offset(y: -36).fixedSize()
            }
        }.padding(.top, vertical ? 42 : 18)
            .opacity(studio.spray == nil ? 1 : 0.001)
            .transaction { $0.animation = nil }
            .onChange(of: dragging) { _, active in if !active { cancelHose() } }
            .onDisappear { cancelHose() }
    }
    private func cancelHose() {
        guard ownsDrag, studio.stage == .wash else { return }
        ownsDrag = false
        studio.cancelHandwork()
        studio.spray = nil
    }
}

struct PigmentPot: View {
    @Bindable var studio: Studio
    let size: CGFloat
    @State private var rise = CGFloat.zero
    var body: some View {
        let open = studio.stage == .bead
        let ink = studio.work.ink.color
        ZStack {
            SurfaceImage(.well, ink)
            SurfaceImage(.lid, ink)
                .shadow(color: .black.opacity(open ? 0 : 0.26), radius: 3 + rise * 9, x: 3, y: 3 + rise * 12)
                .rotationEffect(.degrees(studio.reduced ? 0 : (open ? -32 : -14 * rise)))
                .scaleEffect(studio.reduced ? 1 : 1 + rise * 0.09)
                .offset(y: studio.reduced ? 0 : -size * (open ? 1.36 : rise))
                .opacity(open ? 0 : 1)
                .animation(studio.reduced ? .linear(duration: 0.1) : .easeOut(duration: 0.36), value: open)
        }.frame(width: size, height: size)
            .shadow(color: .black.opacity(0.24), radius: 5, x: 3, y: 6)
            .contentShape(Circle())
            .overlay(alignment: .top) {
                if !open && studio.guided && rise == 0 && !studio.inkPicker {
                    MotionCue("Open pot", direction: .up).fixedSize().offset(y: -40)
                }
            }
            .highPriorityGesture(
                DragGesture(minimumDistance: 3)
                    .onChanged { v in
                        if !open { rise = min(1.12, max(0, -v.translation.height / size)) }
                    }.onEnded { v in
                        if v.translation.height < -size * 0.22 { studio.openInk() }
                        withAnimation(studio.easing) { rise = 0 }
                    }
            )
            .onTapGesture { if !open { studio.inkPicker = true } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(open ? "Open ink pot" : "Lift ink lid")
            .accessibilityIdentifier("inkPot")
            .accessibilityAction { studio.openInk() }
            .popover(isPresented: $studio.inkPicker) {
                InkTray(studio: studio).presentationCompactAdaptation(.popover)
            }
            .task(id: studio.stage) {
                guard studio.stage == .load && !studio.inkChosen else { return }
                try? await Task.sleep(for: .milliseconds(380))
                guard !Task.isCancelled, studio.stage == .load, !studio.inkChosen else { return }
                studio.inkPicker = true
            }
            .padding(.top, size > 96 ? 48 : 24)
    }
}
