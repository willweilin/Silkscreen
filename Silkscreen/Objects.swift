import SwiftUI

private nonisolated enum ToolSurface: Sendable {
    case frame, handle, rubber, bead, trough, emulsion, well, lid, knife, scoop, nozzle

    var size: CGSize {
        switch self {
        case .frame: CGSize(width: 1000, height: 1215)
        case .handle, .rubber, .bead: CGSize(width: 1000, height: 250)
        case .trough, .emulsion: CGSize(width: 1000, height: 1000.0 / 6)
        case .well, .lid: CGSize(width: 360, height: 360)
        case .knife, .scoop: CGSize(width: 144, height: 576)
        case .nozzle: CGSize(width: 180, height: 432)
        }
    }

    @MainActor
    static let images: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 32 * 1_024 * 1_024
        return cache
    }()

    @MainActor
    func image(tint: ToolTint = 0, height: CGFloat? = nil) -> CGImage? {
        let h = height ?? size.height
        let key = "\(self)-\(h)-\(tint.rgb)" as NSString
        if let image = Self.images.object(forKey: key) { return image }
        let image = render(tint: tint, height: h)
        if let image { Self.images.setObject(image, forKey: key, cost: image.height * image.bytesPerRow) }
        return image
    }

    // The oak rails cost more than one frame to draw. Prepare them while
    // the artist is still working on the opening design.
    @MainActor
    static func prepareFrame() async {
        let h = frame.size.height
        let key = "\(frame)-\(h)-0" as NSString
        guard images.object(forKey: key) == nil else { return }
        let image = await Task.detached(priority: .utility) { frame.render(tint: 0, height: h) }.value
        if let image, images.object(forKey: key) == nil {
            images.setObject(image, forKey: key, cost: image.height * image.bytesPerRow)
        }
    }

    private func render(tint: ToolTint, height h: CGFloat) -> CGImage? {
        let pixels = self == .frame ? 1400 : Int(max(320, size.width * 1.36))
        return ToolDrawing.render(width: size.width, height: h, pixels: pixels) { drawing in
            switch self {
            case .frame: drawing.frame(height: h)
            case .handle: drawing.handle()
            case .rubber: drawing.rubber()
            case .bead: drawing.bladeInk(tint)
            case .trough: drawing.trough()
            case .emulsion: drawing.coating()
            case .well: drawing.inkwell(tint)
            case .lid: drawing.lid(tint)
            case .knife: drawing.knife()
            case .scoop: drawing.dollop(tint)
            case .nozzle: drawing.sprayer()
            }
        }
    }
}

private struct SurfaceImage: View {
    var surface: ToolSurface
    var pigment: Color?
    @Environment(\.self) private var environment

    init(_ surface: ToolSurface, _ pigment: Color? = nil) {
        self.surface = surface
        self.pigment = pigment
    }

    var body: some View {
        let color = pigment?.resolve(in: environment)
        let tint = color.map { ToolTint(CGFloat($0.red), CGFloat($0.green), CGFloat($0.blue)) } ?? 0
        if let cg = surface.image(tint: tint) {
            Image(decorative: cg, scale: 1).resizable().interpolation(.high)
        }
    }
}

extension View {
    fileprivate func restingTool(ratio: CGFloat, elevation: CGFloat = 1) -> some View {
        self.aspectRatio(ratio, contentMode: .fit)
            .compositingGroup()
            .shadow(color: .black.opacity(0.24), radius: 1 * elevation, x: 0.4, y: elevation)
            .shadow(color: .black.opacity(0.17), radius: 4 * elevation, x: elevation, y: 3 * elevation)
            .contentShape(Rectangle())
    }
}

/// The only variable dimension is the long side. The rail width on every edge
/// stays at 7% of the full width, so the mesh can use one common aperture.
struct WoodenRailFrame: View {
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let h = 1000 * size.height / max(1, size.width)
            if h > 140, h < 4000, let cg = ToolSurface.frame.image(height: h.rounded()) {
                Image(decorative: cg, scale: 1).resizable().interpolation(.high)
                    .frame(width: size.width, height: size.height)
            }
        }
    }
}

private struct RubberBow: Shape {
    var flex: CGFloat
    var animatableData: CGFloat {
        get { flex }
        set { flex = newValue }
    }

    func path(in r: CGRect) -> Path {
        let edge = r.height * (0.75 + 0.03 * flex)
        let bend = r.height * flex * 0.094
        var path = Path()
        path.move(to: CGPoint(x: r.width * 0.012, y: edge))
        path.addQuadCurve(
            to: CGPoint(x: r.width * 0.988, y: edge),
            control: CGPoint(x: r.midX, y: edge + bend))
        path.addLine(to: CGPoint(x: r.width * 0.988, y: edge + 0.036 * r.height))
        path.addQuadCurve(
            to: CGPoint(x: r.width * 0.012, y: edge + 0.036 * r.height),
            control: CGPoint(x: r.midX, y: edge + 1.18 * bend))
        path.closeSubpath()
        return path
    }
}

struct Squeegee: View {
    var ink: Color
    var flex: CGFloat
    var load: CGFloat

    var body: some View {
        let pressure = min(1, max(0, flex))
        let amount = min(1, max(0, load))
        ZStack {
            // The lip stays on the contact line. Pressure compresses the rubber
            // while the handle rolls forward over the bevel.
            SurfaceImage(.rubber)
                .scaleEffect(y: 1 - 0.19 * pressure, anchor: .bottom)
            RubberBow(flex: pressure)
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.05), .white.opacity(0.17), .clear],
                        startPoint: .top, endPoint: .bottom)
                )
                .opacity(pressure)
            SurfaceImage(.bead, ink)
                .scaleEffect(y: 0.22 + amount * 0.78 + 0.12 * pressure, anchor: .bottom)
                .opacity(min(1, amount * 12))
            GeometryReader { proxy in
                SurfaceImage(.handle)
                    .rotation3DEffect(
                        .degrees(12 * pressure), axis: (x: 1, y: 0, z: 0),
                        anchor: .top, perspective: 0.08
                    )
                    .offset(y: proxy.size.height * pressure * 0.09)
            }
        }
        .restingTool(ratio: 4, elevation: 1.2 - pressure * 0.45)
        .task { await ToolSurface.prepareFrame() }
    }
}

struct ScoopCoater: View {
    var wet: CGFloat
    var body: some View {
        let fraction = max(0, min(1, wet))
        ZStack {
            SurfaceImage(.trough)
            SurfaceImage(.emulsion)
                .scaleEffect(y: 0.16 + 0.84 * fraction, anchor: .top)
                .opacity(min(1, fraction * 12))
        }
        .restingTool(ratio: 6)
    }
}

struct InkPot: View {
    var ink: Color
    var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            SurfaceImage(.well, ink)
            SurfaceImage(.lid, ink)
                .rotationEffect(.degrees(open && !reduced ? -48 : 0))
                .scaleEffect(open && !reduced ? 0.89 : 1)
                .opacity(open ? 0 : 1)
                .animation(reduced ? .linear(duration: 0.1) : .easeInOut(duration: 0.34), value: open)
        }
        .restingTool(ratio: 1)
    }
}

struct PaletteKnife: View {
    var ink: Color
    var load: CGFloat

    var body: some View {
        let amount = min(1, max(0, load))
        ZStack {
            SurfaceImage(.knife)
            SurfaceImage(.scoop, ink)
                .scaleEffect(x: 0.4 + 0.6 * amount, y: 0.13 + 0.87 * amount, anchor: .top)
                .opacity(min(1, amount * 9))
        }
        .restingTool(ratio: 0.25, elevation: 0.84)
    }
}

struct SprayHead: View {
    var body: some View {
        SurfaceImage(.nozzle)
            .restingTool(ratio: 1 / 2.4)
    }
}
