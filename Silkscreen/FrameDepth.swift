import SwiftUI

// Orthographic projection about the back hinge. The near face grows with sin(a)
// while the top of the frame and its mesh foreshorten together by cos(a).
struct FrameDepth: View, Animatable {
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let a = lift * 85 * CGFloat.pi / 180
            let w = size.width
            let rail = 0.07 * w
            let y = size.height * cos(a)
            let dy = w * (0.029 * cos(a) + 0.069 * sin(a))
            let dx = 0.014 * w
            let light = Color(red: 0.77, green: 0.51, blue: 0.29)
            let dark = Color(red: 0.36, green: 0.20, blue: 0.12)
            func face(_ x: CGFloat, _ top: CGFloat, _ span: CGFloat, _ inset: Bool) {
                var panel = Path()
                panel.move(to: .init(x: x, y: top - 0.7))
                panel.addLine(to: .init(x: x + span, y: top - 0.7))
                panel.addLine(to: .init(x: x + span + dx, y: top + dy))
                panel.addLine(to: .init(x: x + dx, y: top + dy))
                panel.closeSubpath()
                ctx.fill(
                    panel,
                    with: .linearGradient(
                        .init(
                            colors: inset
                                ? [dark, light, dark.opacity(0.8)]
                                : [dark, light, Color(red: 0.61, green: 0.37, blue: 0.21), dark]),
                        startPoint: .init(x: x, y: top), endPoint: .init(x: x, y: top + dy)))
                ctx.drawLayer { layer in
                    layer.clip(to: panel)
                    for j in 0..<28 {
                        let v = CGFloat(j) / 28
                        var line = Path()
                        let sy = top + dy * v
                        line.move(to: .init(x: x, y: sy))
                        line.addCurve(
                            to: .init(x: x + span + dx, y: sy + cos(CGFloat(j)) * 1.1),
                            control1: .init(x: x + span * 0.29, y: sy + sin(CGFloat(j)) * 2),
                            control2: .init(x: x + span * 0.68, y: sy - 1))
                        layer.stroke(
                            line, with: .color(j % 4 == 0 ? .white.opacity(0.15) : .black.opacity(0.11)),
                            lineWidth: 0.5)
                    }
                    for v in [0.07, 0.93] {
                        var join = Path()
                        join.move(to: .init(x: x + span * v, y: top))
                        join.addLine(to: .init(x: x + span * v + dx, y: top + dy))
                        layer.stroke(join, with: .color(.black.opacity(0.38)), lineWidth: 1.2)
                    }
                }
            }
            func end(_ x: CGFloat, _ top: CGFloat, _ bottom: CGFloat) {
                var side = Path()
                side.move(to: .init(x: x - 0.5, y: top))
                side.addLine(to: .init(x: x + dx, y: top + dy))
                side.addLine(to: .init(x: x + dx, y: bottom + dy))
                side.addLine(to: .init(x: x - 0.5, y: bottom))
                side.closeSubpath()
                ctx.fill(
                    side,
                    with: .linearGradient(
                        .init(colors: [light, dark]), startPoint: .init(x: x, y: 0),
                        endPoint: .init(x: x + dx, y: 0)))
            }
            end(w, 0, y)
            end(rail, rail * cos(a), y - rail * cos(a))
            face(rail, rail * cos(a), w - rail * 2, true)
            face(0, y, w, false)
        }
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
        let x = min(0.92, max(0.08, p.x - sin(turn) * 0.246))
        let y = min(0.95, max(0.07, p.y + cos(turn) * 0.197))
        let a = atan2(p.x - x, (y - p.y) * 1.25)
        centre = .init(x: x, y: y)
        angle = a
        mouth = .init(x: x + sin(a) * 0.104, y: y - cos(a) * 0.0832)
        tail = .init(x: x - sin(a) * 0.098, y: y + cos(a) * 0.0784)
    }
}

struct RinseHose: View {
    let pose: NozzlePose
    let lefty: Bool
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            Canvas { c, size in
                let start = CGPoint(x: pose.tail.x * w, y: pose.tail.y * h)
                let end = CGPoint(x: lefty ? -0.10 * w : 1.10 * w, y: h * 0.89)
                var curve = Path()
                curve.move(to: start)
                curve.addCurve(
                    to: end,
                    control1: CGPoint(
                        x: start.x - sin(pose.angle) * w * 0.21, y: start.y + cos(pose.angle) * w * 0.21),
                    control2: CGPoint(x: end.x, y: h * 0.60))
                c.stroke(curve, with: .color(Color(white: 0.13)), lineWidth: w * 0.027)
                c.stroke(curve, with: .color(Color(red: 0.22, green: 0.28, blue: 0.29)), lineWidth: w * 0.019)
                c.translateBy(x: -w * 0.004, y: -w * 0.004)
                c.stroke(curve, with: .color(.white.opacity(0.32)), lineWidth: w * 0.005)
            }.shadow(color: .black.opacity(0.35), radius: 3, x: 2, y: 5)
            SprayHead().frame(width: w * 0.089, height: w * 0.2136)
                .rotationEffect(.radians(pose.angle))
                .position(x: w * pose.centre.x, y: h * pose.centre.y)
        }
    }
}
