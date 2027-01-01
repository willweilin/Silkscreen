import SwiftUI

extension View {
    func sheetShadow(_ height: CGFloat = 1) -> some View {
        shadow(color: .black.opacity(0.12), radius: 1.2, x: 0.45, y: 1.3)
            .shadow(color: Color(white: 0.24).opacity(0.16), radius: 8 * height, x: 4 * height, y: 7 * height)
    }
    func printButton(primary: Bool = false, large: Bool = false) -> some View {
        buttonStyle(PrintButton(primary: primary, large: large))
    }
}

extension EnvironmentValues {
    @Entry var actionWidth: CGFloat? = nil
}

struct PrintButton: ButtonStyle {
    @Environment(\.actionWidth) private var actionWidth
    let primary: Bool
    var large = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var enabled
    @Environment(\.dynamicTypeSize) private var textSize

    func makeBody(configuration: Configuration) -> some View {
        let opaque = solid || contrast == .increased
        configuration.label
            .font(large ? .title3.bold() : .headline)
            .lineLimit(1).minimumScaleFactor(0.72).allowsTightening(true)
            .contentTransition(.identity)
            .transaction { $0.animation = nil }
            .multilineTextAlignment(.center)
            .foregroundStyle(primary ? Color.white : Color.graphite)
            .padding(.horizontal, actionWidth == nil ? 19 : 12)
            .padding(.vertical, 7)
            .frame(width: actionWidth)
            .frame(minHeight: large ? 62 : 50)
            .background {
                if opaque { Capsule().fill(primary ? Color.studioRed : .white).stroke(.black.opacity(0.4)) }
            }
            .glassEffect(.regular.tint(primary ? .studioRed : nil).interactive(), in: .capsule)
            .opacity(enabled ? 1 : 0.42)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.capsule)

    }
}

struct GlassIcon: View {
    var title: String
    var symbol: String
    var selected = false
    var action: () -> Void
    init(_ title: String, _ symbol: String, selected: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.selected = selected
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Group {
                if symbol == DrawingTool.fill.icon {
                    FillBucketIcon()
                } else {
                    Image(systemName: symbol)
                }
            }
            .font(.system(size: 22, weight: .semibold))
            .frame(width: 50, height: 50)
            .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(GlassIconPress(selected: selected))
        .foregroundStyle(selected ? .white : Color.graphite)
        .buttonBorderShape(.circle)
        .controlSize(.regular)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(title)
        .help(title)
    }
}

private struct FillBucketIcon: View {
    var body: some View {
        Canvas { context, _ in
            let stroke = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            var pail = Path()
            pail.move(to: CGPoint(x: 2, y: 12))
            pail.addLine(to: CGPoint(x: 12, y: 2))
            pail.addLine(to: CGPoint(x: 21, y: 11))
            pail.addLine(to: CGPoint(x: 11, y: 21))
            pail.closeSubpath()
            context.stroke(pail, with: .foreground, style: stroke)
            var ink = Path()
            ink.move(to: CGPoint(x: 2, y: 12))
            ink.addLine(to: CGPoint(x: 20, y: 12))
            ink.addLine(to: CGPoint(x: 11, y: 21))
            ink.closeSubpath()
            context.fill(ink, with: .foreground)
            var handle = Path()
            handle.move(to: CGPoint(x: 4, y: 2))
            handle.addLine(to: CGPoint(x: 11, y: 9))
            context.stroke(handle, with: .foreground, style: stroke)
            var drop = Path()
            drop.move(to: CGPoint(x: 21, y: 14))
            drop.addCurve(
                to: CGPoint(x: 21, y: 22), control1: CGPoint(x: 20, y: 16), control2: CGPoint(x: 16, y: 22))
            drop.addCurve(
                to: CGPoint(x: 21, y: 14), control1: CGPoint(x: 26, y: 22), control2: CGPoint(x: 22, y: 16))
            context.fill(drop, with: .foreground)
        }.frame(width: 24, height: 24)
    }
}

struct GlassIconPress: ButtonStyle {
    let selected: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .glassEffect(.regular.tint(selected ? .studioRed : nil).interactive(), in: .circle)
            .scaleEffect(configuration.isPressed && !reduce ? 0.90 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .opacity(enabled ? 1 : 0.42)
            .contentShape(Circle())
    }
}
struct PrintSheet: View {
    var image: CGImage?
    var body: some View {
        ZStack {
            Color(red: 0.989, green: 0.979, blue: 0.954)
            if let image { Image(decorative: image, scale: 1).resizable().interpolation(.high) }
        }
        .overlay(Rectangle().strokeBorder(.black.opacity(0.07), lineWidth: 0.6))
        .sheetShadow()
    }
}

struct LiveMarks: View {
    let marks: [Mark]
    var body: some View {
        Canvas { ctx, size in
            ctx.withCGContext { c in
                c.scaleBy(x: size.width, y: size.height)
                c.setStrokeColor(gray: 0.085, alpha: 0.94)
                c.setFillColor(gray: 0.085, alpha: 1)
                for mark in marks { mark.draw(c) }
            }
        }
        .clipped()
    }
}

struct Acetate: View {
    let image: CGImage?
    var sheen: CGFloat = 0
    var isShadow = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.79, green: 0.83, blue: 0.85).opacity(0.37), .white.opacity(0.23),
                            Color(white: 0.46).opacity(0.10),
                        ], startPoint: .topLeading, endPoint: .bottomTrailing))
            if let image { Image(decorative: image, scale: 1).resizable().interpolation(.high) }
            GeometryReader { view in
                let shift = 0.12 + sheen * 0.33
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0), .init(color: .white.opacity(0.06), location: 0.26),
                        .init(color: .white.opacity(0.29), location: 0.27),
                        .init(color: .white.opacity(0.04), location: 0.47),
                        .init(color: .clear, location: 0.48), .init(color: .white.opacity(0.13), location: 0.75),
                        .init(color: .clear, location: 0.76),
                    ], startPoint: UnitPoint(x: shift - 0.3, y: 0.15),
                    endPoint: UnitPoint(x: shift + 0.59, y: 0.78))
            }
        }
        .overlay(Rectangle().strokeBorder(.white.opacity(0.72), lineWidth: 2))
        .overlay(
            Rectangle().strokeBorder(Color(red: 0.60, green: 0.65, blue: 0.68).opacity(0.72), lineWidth: 0.85)
        )
        .shadow(color: .black.opacity(isShadow ? 0.24 : 0.11), radius: isShadow ? 6 : 2, x: 2, y: isShadow ? 6 : 3)
    }
}

// Warp just the cloth. The wooden rails and registration stops never deform.
struct SilkWeave: View {
    var tension: CGFloat = 1
    var blade: CGFloat = -1
    var force: CGFloat = 0
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let spacing = max(1.8, w / 230)
            let loose = 1 - tension
            let columns = Int(w / spacing)
            let rows = Int(h / spacing)
            var weft = Path()
            var warp = Path()
            for row in 0...rows {
                let y = CGFloat(row) * spacing
                let distance = y / h - blade
                let dip = force * h * 0.012 * exp(-distance * distance * 580)
                if loose > 0.001 {
                    for i in 0...70 {
                        let x = CGFloat(i) / 70
                        let flutter = loose * w * 0.028 * sin(17 * x + 1.25 * y / h) * pow(y / h, 1.7)
                        let p = CGPoint(x: x * w, y: y + flutter)
                        if i == 0 { weft.move(to: p) } else { weft.addLine(to: p) }
                    }
                } else {
                    weft.move(to: .init(x: 0, y: y + dip))
                    weft.addLine(to: .init(x: w, y: y + dip))
                }
            }
            for column in 0...columns {
                let x = CGFloat(column) * spacing
                warp.move(to: CGPoint(x: x, y: 0))
                let dx = loose * w * 0.017 * sin(x / w * 18)
                warp.addQuadCurve(to: .init(x: x + dx, y: h), control: .init(x: x - dx, y: h * 0.52))
            }
            context.stroke(weft, with: .color(.white.opacity(loose > 0 ? 0.65 : 0.17)), lineWidth: 0.56)
            context.stroke(warp, with: .color(.black.opacity(loose > 0 ? 0.28 : 0.115)), lineWidth: 0.48)
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

struct RegistrationMarks: View {
    var tint: Color
    var body: some View {
        Canvas { c, s in
            for x in [s.width * 0.08, s.width * 0.92] {
                let y = s.height * 0.083
                let r = s.width * 0.029
                var p = Path()
                p.move(to: .init(x: x - r, y: y))
                p.addLine(to: .init(x: x + r, y: y))
                p.move(to: .init(x: x, y: y - r))
                p.addLine(to: .init(x: x, y: y + r))
                p.addEllipse(in: .init(x: x - r * 0.53, y: y - r * 0.53, width: r * 1.06, height: r * 1.06))
                c.stroke(p, with: .color(tint), lineWidth: 1.6)
            }
        }
    }
}

struct DryingSheen: View {
    let reduced: Bool
    @State private var settled = false
    var body: some View {
        GeometryReader { geo in
            LinearGradient(
                colors: [.clear, .white.opacity(0.20), .white.opacity(0.37), .clear], startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .offset(y: reduced ? 0 : geo.size.height * (settled ? 0.6 : -0.6))
            .opacity(settled ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: reduced ? 0.12 : 0.55)) { settled = true }
            }
        }
    }
}
