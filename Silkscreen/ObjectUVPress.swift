import SwiftUI

// A fixed oblique camera looks across the hinge toward the right side of the
// exposure unit. Coordinates in this scene are machine units, not screen points.
private nonisolated enum UVBed {
    static let width: CGFloat = 1000
    static let height: CGFloat = 1302
    static let frameWidth: CGFloat = 460
    static let opening: CGFloat = frameWidth * 0.86
    static let axes = CGAffineTransform(a: 0.578, b: -0.451, c: 0.816, d: 0.319, tx: 0, ty: 0)

    static func point(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0) -> CGPoint {
        let p = CGPoint(x: x, y: y).applying(axes)
        return .init(x: 36 + p.x, y: 891 + p.y - z * 0.833)
    }

    static func box(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
        _ z: CGFloat = 0, radius: CGFloat = 0
    ) -> Path {
        let origin = point(x, y, z)
        var map = axes
        map.tx = origin.x
        map.ty = origin.y
        return Path(
            roundedRect: CGRect(x: 0, y: 0, width: w, height: h),
            cornerRadius: radius
        ).applying(map)
    }

    static func polygon(_ points: [CGPoint]) -> Path {
        var shape = Path()
        shape.addLines(points)
        shape.closeSubpath()
        return shape
    }

    static func position(_ p: CGPoint) -> CGPoint {
        let start = point(32 + 0.07 * frameWidth, 53 + 0.07 * frameWidth, 38)
        let flat = CGPoint(x: p.x - start.x, y: p.y - start.y).applying(axes.inverted())
        return .init(x: flat.x / opening, y: flat.y / (opening * 1.25))
    }
}

private struct UVChassis: View {
    var lit: Bool

    var body: some View {
        Canvas { c, _ in
            let p = UVBed.point
            let body = UVBed.polygon([
                p(0, 0, 0), p(0, 762, 0), p(524, 762, 0),
                p(524, 762, -125), p(0, 762, -125), p(0, 0, -125),
            ])
            c.drawLayer { shade in
                shade.addFilter(.shadow(color: .black.opacity(0.27), radius: 30, x: 13, y: 25))
                shade.fill(body, with: .color(Color(white: 0.32)))
            }
            let front = UVBed.polygon([p(0, 0, 0), p(0, 762, 0), p(0, 762, -124), p(0, 0, -124)])
            let end = UVBed.polygon([p(0, 762, 0), p(524, 762, 0), p(524, 762, -124), p(0, 762, -124)])
            c.fill(
                front,
                with: .linearGradient(
                    .init(colors: [
                        Color(white: 0.76), Color(white: 0.87), Color(white: 0.81), Color(white: 0.69),
                    ]), startPoint: p(0, 0, 0), endPoint: p(0, 762, 0)))
            c.fill(
                end,
                with: .linearGradient(
                    .init(colors: [Color(white: 0.53), Color(white: 0.71), Color(white: 0.62)]),
                    startPoint: p(0, 762, 0), endPoint: p(524, 762, -124)))
            for z: CGFloat in [-14, -105, -107] {
                var seam = Path()
                seam.addLines([p(0, 0, z), p(0, 762, z), p(524, 762, z)])
                c.stroke(seam, with: .color(z == -107 ? .white.opacity(0.5) : .black.opacity(0.27)), lineWidth: 2)
            }
            for i in 0..<19 {
                let y = CGFloat(i * 12 + 45)
                var slit = Path()
                slit.move(to: p(0, y, -43))
                slit.addLine(to: p(0, y, -83))
                c.stroke(slit, with: .color(.white.opacity(0.75)), style: .init(lineWidth: 7, lineCap: .round))
                c.stroke(slit, with: .color(.black.opacity(0.63)), style: .init(lineWidth: 5, lineCap: .round))
            }
            for y: CGFloat in [20, 738] {
                let centre = p(0, y, -58)
                let bolt = Path(ellipseIn: CGRect(x: centre.x - 4, y: centre.y - 6, width: 8, height: 12))
                c.fill(
                    bolt,
                    with: .linearGradient(
                        .init(colors: [.white, .gray, .black]),
                        startPoint: p(0, y, -52), endPoint: p(0, y, -64)))
            }
            let top = UVBed.box(0, 0, 524, 762, radius: 5)
            c.fill(
                top,
                with: .linearGradient(
                    .init(colors: [.white, Color(red: 0.94, green: 0.94, blue: 0.92), .white]),
                    startPoint: p(0, 0, 0), endPoint: p(524, 762, 0)))
            c.stroke(top, with: .color(.white.opacity(0.85)), lineWidth: 3)
            let seal = UVBed.box(13, 27, 498, 616, radius: 13)
            c.fill(seal, with: .color(Color(white: 0.2)))
            let glass = UVBed.box(21, 35, 482, 600, radius: 9)
            c.fill(
                glass,
                with: .linearGradient(
                    .init(colors: [
                        Color(red: 0.47, green: 0.57, blue: 0.6), .white, Color(white: 0.53),
                    ]), startPoint: p(0, 0, 0), endPoint: p(524, 635, 0)))
            if lit {
                c.drawLayer { glow in
                    glow.addFilter(.shadow(color: .purple.opacity(0.95), radius: 27))
                    glow.stroke(seal, with: .color(.purple), lineWidth: 13)
                }
            }
            for x: CGFloat in [74, 380] {
                let pin = UVBed.box(x, 1, 68, 30, 24, radius: 8)
                c.fill(
                    pin,
                    with: .linearGradient(
                        .init(colors: [.black, .gray, .black]),
                        startPoint: p(x, 1, 24), endPoint: p(x, 31, 24)))
            }
            // A narrow witness window under the top plate lights only during exposure.
            let light = UVBed.box(40, 693, 282, 20, radius: 9)
            c.fill(light, with: .color(Color(white: 0.18)))
            for j in 0..<27 {
                let piece = UVBed.box(45 + CGFloat(j * 10), 697, 6, 12, radius: 2)
                c.fill(piece, with: .color(lit ? .purple : Color(white: 0.36)))
            }
        }
    }
}

private struct UVLid: View, Animatable {
    var closure: CGFloat
    var lit: Bool
    var animatableData: CGFloat {
        get { closure }
        set { closure = newValue }
    }

    var body: some View {
        Canvas { c, _ in
            let angle = min(1, max(0, 1 - closure)) * CGFloat.pi / 2
            let cs = cos(angle)
            let sn = sin(angle)
            func p(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CGPoint {
                UVBed.point(8 + x, 14 + y * cs - z * sn, 38 + y * sn + z * cs)
            }
            func panel(_ inset: CGFloat, _ z: CGFloat) -> Path {
                UVBed.polygon([
                    p(inset, inset, z), p(508 - inset, inset, z),
                    p(508 - inset, 640 - inset, z), p(inset, 640 - inset, z),
                ])
            }
            let edge = UVBed.polygon([p(0, 0, 0), p(0, 640, 0), p(0, 640, 33), p(0, 0, 33)])
            let front = UVBed.polygon([p(0, 640, 0), p(508, 640, 0), p(508, 640, 33), p(0, 640, 33)])
            let underside = 0.552 * cs < 0.481 * sn
            if !underside {
                c.drawLayer { layer in
                    layer.addFilter(.shadow(color: .black.opacity(0.27), radius: 13, x: 8, y: 10))
                    layer.fill(panel(0, 0), with: .color(.black))
                }
            }
            c.fill(
                edge,
                with: .linearGradient(
                    .init(colors: [Color(white: 0.5), Color(white: 0.85), Color(white: 0.62)]),
                    startPoint: p(0, 0, 0), endPoint: p(0, 640, 0)))
            c.fill(
                front,
                with: .linearGradient(
                    .init(colors: [Color(white: 0.51), Color(white: 0.86)]),
                    startPoint: p(0, 640, 0), endPoint: p(508, 640, 33)))
            let z: CGFloat = underside ? 0 : 33
            c.fill(
                panel(0, z),
                with: .linearGradient(
                    .init(colors: [.white, Color(white: 0.87), .white]),
                    startPoint: p(0, 0, z), endPoint: p(508, 640, z)))
            c.stroke(panel(0, z), with: .color(.black.opacity(0.2)), lineWidth: 2)
            if underside {
                c.fill(panel(19, 0), with: .color(Color(white: 0.13)))
                c.fill(
                    panel(28, 0),
                    with: .linearGradient(
                        .init(colors: [
                            Color(white: 0.55), Color(white: 0.35), Color(white: 0.22),
                        ]), startPoint: p(0, 640, 0), endPoint: p(508, 0, 0)))
                c.stroke(panel(35, 0), with: .color(.black.opacity(0.26)), lineWidth: 4)
                for x: CGFloat in [80, 370] {
                    let hinge = UVBed.polygon([p(x, 1, 0), p(x + 60, 1, 0), p(x + 60, 48, 0), p(x, 48, 0)])
                    c.fill(
                        hinge,
                        with: .linearGradient(
                            .init(colors: [.black, .gray, .black]),
                            startPoint: p(x, 1, 0), endPoint: p(x, 48, 0)))
                }
            } else {
                c.stroke(panel(18, 33), with: .color(.black.opacity(0.09)), lineWidth: 2)
                c.stroke(panel(21, 33), with: .color(.white.opacity(0.84)), lineWidth: 2)
                let grip = UVBed.polygon([p(148, 560, 34), p(360, 560, 34), p(360, 603, 34), p(148, 603, 34)])
                c.fill(
                    grip,
                    with: .linearGradient(
                        .init(colors: [.black, Color(white: 0.34), .black]),
                        startPoint: p(148, 560, 34), endPoint: p(148, 603, 34)))
                if lit {
                    var bar = Path()
                    bar.move(to: p(0, 4, 0))
                    bar.addLine(to: p(0, 640, 0))
                    bar.addLine(to: p(508, 640, 0))
                    c.drawLayer { glow in
                        glow.addFilter(.shadow(color: .purple.opacity(0.98), radius: 21))
                        glow.stroke(bar, with: .color(.purple), lineWidth: 11)
                        glow.stroke(bar, with: .color(Color(red: 0.9, green: 0.75, blue: 1)), lineWidth: 3)
                    }
                }
            }
        }
    }
}

private struct UVScreen: View, Animatable {
    let mesh: CGImage?
    let mask: CGImage?
    let offset: CGPoint
    var peel: CGFloat
    var animatableData: CGFloat {
        get { peel }
        set { peel = newValue }
    }

    var body: some View {
        Canvas { c, _ in
            let p = UVBed.point
            let side = UVBed.polygon([p(32, 53, 36), p(32, 612, 36), p(32, 612, 4), p(32, 53, 4)])
            let end = UVBed.polygon([p(32, 612, 36), p(492, 612, 36), p(492, 612, 4), p(32, 612, 4)])
            let walnut = Color(red: 0.53, green: 0.29, blue: 0.14)
            c.fill(side, with: .color(walnut))
            c.fill(end, with: .color(Color(red: 0.68, green: 0.43, blue: 0.24)))
            for z: CGFloat in [9, 18, 22, 24, 30] {
                var grain = Path()
                grain.addLines([p(32, 53, z), p(32, 612, z), p(492, 612, z)])
                c.stroke(grain, with: .color(.white.opacity(0.16)), lineWidth: 1.3)
            }
            if let screen = c.resolveSymbol(id: "screen") {
                let corner = p(32, 53, 36)
                var face = c
                face.translateBy(x: corner.x, y: corner.y)
                face.concatenate(UVBed.axes)
                face.draw(screen, at: .zero, anchor: .topLeading)
            }
            // Integrate the local bend to avoid stretching the artwork as the
            // loose end comes up. Each segment is a strip of the same acetate.
            guard let mask else { return }
            let width = UVBed.opening
            let height = width * 1.25
            let x = 64.2 + offset.x * width
            let y = 85.2 + offset.y * height
            let count = peel > 0.001 ? 24 : 1
            let step = height / CGFloat(count)
            let bitmap = Image(decorative: mask, scale: 1)
            var cursor = y
            var altitude: CGFloat = 38
            for j in 0..<count {
                let t = CGFloat(j) / CGFloat(count)
                let bend = max(0, min(1, (peel - (1 - t) * 0.81) * 3.8))
                let a = 1.57 * bend * bend * (3 - 2 * bend)
                let corner = p(x, cursor, altitude)
                var strip = c
                strip.translateBy(x: corner.x, y: corner.y)
                let plane = CGAffineTransform(
                    a: 0.578, b: -0.451, c: 0.816 * cos(a),
                    d: 0.319 * cos(a) - 0.833 * sin(a), tx: 0, ty: 0)
                if abs(plane.a * plane.d - plane.b * plane.c) > 0.002 {
                    strip.concatenate(plane)
                    let rect = CGRect(x: 0, y: 0, width: width, height: step + 0.15)
                    strip.clip(to: Path(rect))
                    let sheet = CGRect(x: 0, y: -CGFloat(j) * step, width: width, height: height)
                    strip.fill(Path(sheet), with: .color(.white.opacity(0.13 + 0.25 * bend)))
                    strip.draw(bitmap, in: sheet)
                    strip.stroke(Path(sheet), with: .color(.white.opacity(0.84)), lineWidth: 4.5)
                    strip.fill(
                        Path(sheet),
                        with: .linearGradient(
                            .init(colors: [.white.opacity(0), .white.opacity(0.22), .clear, .white.opacity(0.06)]),
                            startPoint: sheet.origin, endPoint: .init(x: width, y: sheet.maxY)))
                }
                cursor += step * cos(a)
                altitude += step * sin(a)
            }
        } symbols: {
            ZStack {
                Color(red: 0.05, green: 0.54, blue: 0.53)
                if let mesh {
                    Image(decorative: mesh, scale: 1).resizable()
                        .frame(width: UVBed.opening, height: UVBed.opening * 1.25)
                }
                SilkWeave().frame(width: UVBed.opening, height: UVBed.opening * 1.25)
                WoodenRailFrame()
            }
            .frame(width: UVBed.frameWidth, height: UVBed.frameWidth * 1.215)
            .tag("screen")
        }
    }
}

private struct UVCue: View {
    let degrees: Double
    @State private var far = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Image(systemName: "chevron.right.2")
            .font(.system(size: 23, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
            .offset(x: far ? 8 : -3)
            .rotationEffect(.degrees(degrees))
            .onAppear {
                if !reduced {
                    withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { far = true }
                }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

private struct UVSwitchFace: View {
    let on: Bool
    var body: some View {
        Canvas { c, _ in
            let edge = UVBed.box(399, 678, 112, 62, 1, radius: 13)
            c.fill(edge, with: .color(Color(white: 0.12)))
            c.stroke(edge, with: .color(Color(white: 0.57)), lineWidth: 3)
            let key = UVBed.box(408, 684, 94, 50, on ? 1 : 8, radius: 9)
            c.fill(
                key,
                with: .linearGradient(
                    .init(colors: [Color(white: 0.28), Color(white: 0.04)]),
                    startPoint: UVBed.point(408, 684), endPoint: UVBed.point(502, 734)))
            c.stroke(key, with: .color(.black), lineWidth: 2)
            let indicator = UVBed.box(359, 697, 24, 24, 2, radius: 12)
            c.fill(indicator, with: .color(on ? .purple : .gray))
            if on {
                c.drawLayer { layer in
                    layer.addFilter(.shadow(color: .purple, radius: 14))
                    layer.fill(indicator, with: .color(Color(red: 0.89, green: 0.72, blue: 1)))
                }
            }
        }
    }
}

struct UVPressView: View {
    let studio: Studio
    @GestureState private var dragLid: CGFloat = 0
    @GestureState private var draggingFilm = false
    @GestureState private var peel: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let ratio = max(0.001, w / UVBed.width)
            let closed = studio.stage == .closed
            let removing = studio.stage == .peel
            let power = UVBed.point(455, 709, 7)
            ZStack {
                UVChassis(lit: studio.exposing)
                UVScreen(mesh: studio.mesh, mask: studio.mask, offset: studio.work.film.offset, peel: peel)
                UVLid(closure: closed ? 1 : dragLid, lit: studio.exposing)
                UVSwitchFace(on: studio.exposing)
            }
            .frame(width: UVBed.width, height: UVBed.height)
            .scaleEffect(ratio)
            .position(x: w / 2, y: h / 2)
            .allowsHitTesting(false)

            if !closed {
                if removing {
                    Color.clear.frame(width: w * 0.76, height: h * 0.34)
                        .contentShape(Rectangle())
                        .gesture(peelGesture(height: h))
                        .accessibilityElement()
                        .accessibilityLabel("Lift film")
                        .accessibilityHint("Drag the film up to take it off the screen.")
                        .accessibilityIdentifier("uvPeel")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { liftFilm() }
                        .position(x: w * 0.48, y: h * 0.644)
                    if peel == 0 {
                        UVCue(degrees: -104)
                            .position(x: w * 0.645, y: h * 0.683)
                    }
                } else {
                    Color.clear.frame(width: w * 0.74, height: h * 0.34)
                        .contentShape(Rectangle())
                        .gesture(filmGesture(scale: ratio))
                        .accessibilityElement()
                        .accessibilityLabel("Position film")
                        .accessibilityHint("Drag to position your artwork. Activate to center it.")
                        .accessibilityIdentifier("uvFilm")
                        .accessibilityAction { shift(0, 0) }
                        .accessibilityAction(named: "Move left") { shift(-0.01, 0) }
                        .accessibilityAction(named: "Move right") { shift(0.01, 0) }
                        .accessibilityAction(named: "Move up") { shift(0, -0.01) }
                        .accessibilityAction(named: "Move down") { shift(0, 0.01) }
                        .position(x: w * 0.48, y: h * 0.644)
                    Color.clear.frame(width: w * 0.33, height: h * 0.44)
                        .contentShape(Rectangle())
                        .gesture(lidGesture(width: w))
                        .accessibilityElement()
                        .accessibilityLabel("Close lid")
                        .accessibilityHint("Drag right to lower the lid over the screen.")
                        .accessibilityIdentifier("uvLid")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { closeLid() }
                        .position(x: w * 0.19, y: h * 0.351)
                    if dragLid == 0 {
                        UVCue(degrees: 19)
                            .position(x: w * 0.233, y: h * 0.355)
                    }
                }
            }
            Button {
                studio.expose()
            } label: {
                Image(systemName: "power")
                    .font(.system(size: max(10, w * 0.036), weight: .semibold))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(-24))
                    .scaleEffect(y: 0.78)
                    .frame(width: max(44, w * 0.116), height: max(44, w * 0.095))
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Switch on")
            .accessibilityIdentifier("uvPower")
            .buttonStyle(PhysicalPress())
            .disabled(!closed || studio.exposing)
            .position(x: power.x * ratio, y: power.y * ratio)
            if closed && !studio.exposing {
                UVCue(degrees: 64)
                    .position(x: power.x * ratio - 12, y: power.y * ratio - max(28, w * 0.106))
            }
        }
        .coordinateSpace(name: "UV table")
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("uvMachine")
        .onChange(of: draggingFilm) { _, active in
            if !active && studio.gestureStage == .position { studio.cancelHandwork() }
        }
        .onDisappear {
            if studio.gestureStage == .position { studio.cancelHandwork() }
        }
    }

    private func filmGesture(scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("UV table"))
            .updating($draggingFilm) { _, state, _ in state = true }
            .onChanged { value in
                guard studio.stage == .position else { return }
                if !studio.touching {
                    studio.begin(
                        UVBed.position(
                            CGPoint(
                                x: value.startLocation.x / scale,
                                y: value.startLocation.y / scale)), force: nil)
                }
                studio.drag(
                    UVBed.position(CGPoint(x: value.location.x / scale, y: value.location.y / scale)), force: nil)
            }
            .onEnded { value in
                if studio.gestureStage == .position {
                    studio.end(UVBed.position(CGPoint(x: value.location.x / scale, y: value.location.y / scale)))
                }
            }
    }

    private func lidGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .updating($dragLid) { v, state, _ in
                let d = v.translation.width + v.translation.height * 0.48
                state = max(0, min(1, d / max(1, width * 0.62)))
            }
            .onEnded { v in
                if v.translation.width + v.translation.height * 0.48 > width * 0.21 { closeLid() }
            }
    }

    private func peelGesture(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .updating($peel) { v, state, _ in
                state = max(0, min(1, -v.translation.height / max(1, height * 0.23)))
            }
            .onEnded { v in
                if -v.translation.height > height * 0.092 { liftFilm() }
            }
    }

    private func shift(_ x: CGFloat, _ y: CGFloat) {
        guard studio.stage == .position, !studio.touching else { return }
        let offset = studio.work.film.offset
        studio.checkpoint()
        studio.work.film.offset =
            x == 0 && y == 0
            ? .zero : CGPoint(x: min(0.13, max(-0.13, offset.x + x)), y: min(0.13, max(-0.13, offset.y + y)))
        studio.save()
    }

    private func closeLid() {
        guard studio.stage == .position, !studio.touching else { return }
        studio.move(.closed, effect: .latch)
    }

    private func liftFilm() {
        guard studio.stage == .peel else { return }
        studio.move(.wash, effect: .slide)
    }
}

// The tutorial reuses the same camera, hinge, gasket, and moving film.
struct UVPressDemonstration: View {
    let phase: CGFloat
    let mask: CGImage
    private func ramp(_ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        let t = min(1, max(0, (phase - lower) / (upper - lower)))
        return t * t * (3 - 2 * t)
    }
    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / UVBed.width, geometry.size.height / UVBed.height)
            let lit = phase > 0.36 && phase < 0.59
            ZStack {
                UVChassis(lit: lit)
                UVScreen(mesh: nil, mask: mask, offset: .zero, peel: ramp(0.83, 1))
                UVLid(closure: ramp(0.08, 0.34) - ramp(0.59, 0.82), lit: lit)
                UVSwitchFace(on: lit)
            }
            .frame(width: UVBed.width, height: UVBed.height)
            .scaleEffect(scale)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
    }
}
