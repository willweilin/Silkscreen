import SwiftUI

// Both the textured face and the timber edges use one perspective transform.
// The back rail sits on y = 0 and therefore stays on the hinge for every angle.
private struct HingePlane {
    let width: CGFloat
    let height: CGFloat
    let angle: CGFloat
    let convergence: CGFloat

    init(size: CGSize, lift: CGFloat, reach: CGFloat) {
        width = size.width
        height = size.height
        angle = min(1, max(0, lift)) * CGFloat.pi * 0.478
        // Limit expansion to the available bench, including registration drift.
        let depth = sin(angle)
        convergence = depth * depth * (1 - 1 / max(1, reach)) / max(1, height)
    }

    var transform: ProjectionTransform {
        var t = ProjectionTransform()
        t.m21 = -width * 0.5 * convergence
        t.m22 = cos(angle)
        t.m23 = -convergence
        return t
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let scale = 1 / (1 - convergence * y)
        return CGPoint(x: width / 2 + (x - width / 2) * scale, y: y * cos(angle) * scale)
    }
}

struct HingeProjection: GeometryEffect {
    var lift: CGFloat
    var reach: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        HingePlane(size: size, lift: lift, reach: reach).transform
    }
}

struct FrameDepth: View, Animatable {
    var lift: CGFloat
    var reach: CGFloat = 1.28
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            Canvas { ctx, _ in
                ctx.translateBy(x: size.width * 0.24, y: 0)
                let plane = HingePlane(size: size, lift: lift, reach: reach)
                let w = size.width
                let h = size.height
                let rail = w * 0.07
                let depth = w * (0.021 * cos(plane.angle) + 0.059 * sin(plane.angle))
                let side = w * 0.009 * cos(plane.angle)
                let light = Color(red: 0.85, green: 0.60, blue: 0.37)
                let mid = Color(red: 0.65, green: 0.39, blue: 0.21)
                let dark = Color(red: 0.34, green: 0.18, blue: 0.09)
                func outline(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Path {
                    var p = Path()
                    p.move(to: a)
                    p.addLine(to: b)
                    p.addLine(to: c)
                    p.addLine(to: d)
                    p.closeSubpath()
                    return p
                }
                func underside(_ p: CGPoint) -> CGPoint {
                    CGPoint(x: p.x + side, y: p.y + depth)
                }
                func grain(_ left: CGPoint, _ right: CGPoint, inside: Bool) {
                    let span = right.x - left.x
                    let face = outline(left, right, underside(right), underside(left))
                    let colors = inside ? [dark, mid, light, dark] : [mid, light, mid, dark]
                    ctx.fill(
                        face,
                        with: .linearGradient(.init(colors: colors), startPoint: left, endPoint: underside(left)))
                    ctx.drawLayer { layer in
                        layer.clip(to: face)
                        var streaks = Path()
                        var glints = Path()
                        for j in 0..<32 {
                            let y = left.y + depth * CGFloat(j) / 32
                            let t = CGFloat(j) * 1.72
                            var line = Path()
                            line.move(to: .init(x: left.x, y: y))
                            line.addCurve(
                                to: .init(x: right.x + side, y: y + cos(t) * 1.2),
                                control1: .init(x: left.x + span * 0.32, y: y + sin(t) * 2),
                                control2: .init(x: left.x + span * 0.78, y: y - 1))
                            if j % 3 == 0 { glints.addPath(line) } else { streaks.addPath(line) }
                        }
                        layer.stroke(streaks, with: .color(.black.opacity(0.12)), lineWidth: 0.55)
                        layer.stroke(glints, with: .color(.white.opacity(0.23)), lineWidth: 0.6)
                        if !inside {
                            for fraction: CGFloat in [0.07, 0.93] {
                                var seam = Path()
                                let top = CGPoint(x: left.x + span * fraction, y: left.y)
                                seam.move(to: top)
                                seam.addLine(to: underside(top))
                                layer.stroke(seam, with: .color(.black.opacity(0.4)), lineWidth: 1)
                            }
                        }
                    }
                }
                let innerA = plane.point(rail, rail)
                let innerB = plane.point(w - rail, rail)
                let innerC = plane.point(w - rail, h - rail)
                let innerD = plane.point(rail, h - rail)
                // The projected aperture occludes all inside faces, even at a grazing angle.
                let unclipped = ctx
                ctx.clip(to: outline(innerA, innerB, innerC, innerD))
                grain(innerA, innerB, inside: true)
                ctx.fill(
                    outline(innerA, underside(innerA), underside(innerD), innerD),
                    with: .linearGradient(
                        .init(colors: [dark, light]), startPoint: innerA,
                        endPoint: .init(x: innerA.x + side, y: innerA.y)))
                // With the frame raised, the near edge widens enough to reveal
                // the right inner wall. Its back edge meets the end of the top rail.
                func showsInside(_ far: CGPoint, _ near: CGPoint) -> Bool {
                    (near.x - far.x) * depth > (near.y - far.y) * side
                }
                if showsInside(innerB, innerC) {
                    ctx.fill(
                        outline(innerB, underside(innerB), underside(innerC), innerC),
                        with: .linearGradient(
                            .init(colors: [dark, mid, dark]), startPoint: innerB, endPoint: innerC))
                }
                ctx = unclipped
                let a = plane.point(w, 0)
                let b = plane.point(w, h)
                if !showsInside(a, b) {
                    let right = outline(a, underside(a), underside(b), b)
                    ctx.fill(right, with: .linearGradient(.init(colors: [mid, dark]), startPoint: a, endPoint: b))
                }
                grain(plane.point(0, h), b, inside: false)
            }
            .frame(width: size.width * 1.48, height: size.height + size.width * 0.12)
            .offset(x: -size.width * 0.24)
        }.allowsHitTesting(false)
    }
}

struct RailGrip: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var rise = false
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "chevron.up.2").offset(y: rise && !reduced ? -2 : 2)
            Text("Drag to lift")
        }.font(.subheadline.bold()).padding(.horizontal, 16).frame(height: 36)
            .glassEffect(.regular, in: .capsule)
            .shadow(color: .black.opacity(0.16), radius: 3, y: 3)
            .onAppear {
                if !reduced {
                    withAnimation(.easeInOut(duration: 0.74).repeatCount(6, autoreverses: true)) { rise = true }
                }
            }
            .allowsHitTesting(false)
    }
}

// One pose drives the hose, metal head and the source of the GPU jet.
nonisolated struct NozzlePose {
    let centre, mouth, tail: CGPoint
    let angle: CGFloat
    init(_ p: CGPoint, lefty: Bool) {
        let t = min(1, max(0, (p.y - 0.58) / 0.36))
        let turn = (0.46 + 2.20 * t * t * (3 - 2 * t)) * (lefty ? 1.0 : -1.0)
        // Keep the handle under the finger on the trip from the dock.
        // Ease into aiming once the nozzle reaches the tray.
        let outside = max(0, -p.x, p.x - 1, -p.y, p.y - 1)
        let blend = min(1, outside / 0.32)
        let x = p.x - sin(turn) * 0.246 * (1 - blend)
        let y = p.y + cos(turn) * 0.197 * (1 - blend)
        let a = turn * (1 - blend) + (lefty ? 0.32 : -0.32) * blend
        centre = .init(x: x, y: y)
        angle = a
        mouth = .init(x: x + sin(a) * 0.104, y: y - cos(a) * 0.0832)
        tail = .init(x: x - sin(a) * 0.098, y: y + cos(a) * 0.0784)
    }
}

struct RinseHose: View {
    let pose: NozzlePose
    let lefty: Bool
    let bench: CGSize
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let extraX = max(w * 0.62, (bench.width - w) * 0.5 + 220)
            let extraY = max(h * 0.5, bench.height - h + 140)
            Canvas { c, size in
                c.translateBy(x: extraX, y: h * 0.25)
                let start = CGPoint(x: pose.tail.x * w, y: pose.tail.y * h)
                let end = CGPoint(x: lefty ? -0.39 * w : 1.39 * w, y: h + extraY)
                var curve = Path()
                curve.move(to: start)
                curve.addCurve(
                    to: end,
                    control1: CGPoint(
                        x: start.x - sin(pose.angle) * w * 0.21, y: start.y + cos(pose.angle) * w * 0.21),
                    control2: CGPoint(x: end.x, y: max(h * 0.76, start.y + 0.12 * h)))
                c.stroke(curve, with: .color(Color(white: 0.13)), lineWidth: w * 0.027)
                c.stroke(curve, with: .color(Color(red: 0.22, green: 0.28, blue: 0.29)), lineWidth: w * 0.019)
                c.translateBy(x: -w * 0.004, y: -w * 0.004)
                c.stroke(curve, with: .color(.white.opacity(0.32)), lineWidth: w * 0.005)
            }.frame(width: w + 2 * extraX, height: h * 1.25 + extraY)
                .offset(x: -extraX, y: -h * 0.25)
                .shadow(color: .black.opacity(0.35), radius: 3, x: 2, y: 5)
            SprayHead().frame(width: w * 0.089, height: w * 0.2136)
                .rotationEffect(.radians(pose.angle))
                .position(x: w * pose.centre.x, y: h * pose.centre.y)
        }
    }
}
