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

struct PrintButton: ButtonStyle {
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
            .multilineTextAlignment(.center)
            .foregroundStyle(primary ? Color.white : Color.graphite)
            .padding(.horizontal, large ? 34 : textSize.isAccessibilitySize ? 14 : 17)
            .padding(.vertical, 7)
            .frame(minHeight: large ? 54 : 42)
            .background {
                if opaque { Capsule().fill(primary ? Color.studioRed : .white).stroke(.black.opacity(0.4)) }
            }
            .glassEffect(.regular.tint(primary ? .studioRed : nil).interactive(), in: .capsule)
            .opacity(enabled ? 1 : 0.42)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed && !reduced ? 0.957 : 1)
            .animation(.spring(duration: 0.22, bounce: 0.16), value: configuration.isPressed)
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
            Label(title, systemImage: symbol).labelStyle(.iconOnly)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 22, height: 24)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.glass(.regular.tint(selected ? .studioRed : nil).interactive()))
        .foregroundStyle(selected ? .white : Color.graphite)
        .buttonBorderShape(.circle)
        .controlSize(.regular)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(title)
        .help(title)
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

struct Rinse: View {
    var at: CGPoint
    var reduced: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 45, paused: reduced)) { time in
            Canvas { ctx, s in
                let tick = time.date.timeIntervalSinceReferenceDate
                let w = s.width
                let h = s.height
                let x = at.x * w
                let y = at.y * h
                let mist = CGRect(x: x - w * 0.22, y: y - w * 0.22, width: w * 0.44, height: w * 0.44)
                ctx.fill(
                    Path(ellipseIn: mist),
                    with: .radialGradient(
                        .init(colors: [.white.opacity(0.44), .cyan.opacity(0.02)]), center: .init(x: x, y: y),
                        startRadius: 0, endRadius: w * 0.22))
                for n in 0..<84 {
                    let f = (tick * 2.4 + Double(n) * 0.328).truncatingRemainder(dividingBy: 1)
                    let a = Double(n) * 2.39996
                    let pt = CGPoint(
                        x: x + w * cos(a) * 0.197 * f, y: y + w * (0.14 * (1 - f) + sin(a) * 0.185 * f))
                    let r = 0.6 + f * 1.65
                    ctx.fill(
                        Path(ellipseIn: .init(x: pt.x, y: pt.y, width: r, height: r * 1.48)),
                        with: .color(.white.opacity(0.8 - f * 0.33)))
                    if n % 5 == 0 {
                        var drip = Path()
                        let dy = min(h + 6, pt.y + f * f * 0.48 * h)
                        drip.move(to: .init(x: pt.x, y: dy - 12))
                        drip.addLine(to: .init(x: pt.x + 1, y: dy))
                        ctx.stroke(
                            drip, with: .color(.white.opacity(0.37)),
                            style: .init(lineWidth: 1.45, lineCap: .round))
                    }
                }
            }
        }
        .clipped()
    }
}

struct ExposureBox: View {
    var closed: Bool
    var running: Bool
    var width: CGFloat
    var height: CGFloat
    var reduced: Bool
    var start: () -> Void

    var body: some View {
        let w = width
        let h = height
        ZStack {
            RoundedRectangle(cornerRadius: w * 0.052)
                .fill(
                    LinearGradient(
                        colors: [.white, Color(white: 0.82)], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .strokeBorder(Color(white: 0.75), lineWidth: 1)
                .shadow(color: .black.opacity(0.34), radius: 1, y: 3)
                .shadow(color: .black.opacity(0.14), radius: 13, x: 8, y: 12)
            RoundedRectangle(cornerRadius: w * 0.02)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.19), Color(white: 0.38), Color(white: 0.11)],
                        startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: w * 1.016, height: h * 1.014)
            if running {
                RoundedRectangle(cornerRadius: 15)
                    .stroke(.purple.opacity(0.8), lineWidth: 6).blur(radius: 6)
                    .frame(width: w * 1.022, height: h * 1.017)
            }
            HStack(spacing: w * 0.42) {
                ForEach(0..<2, id: \.self) { _ in
                    Capsule().fill(
                        LinearGradient(colors: [.black, .gray, .black], startPoint: .top, endPoint: .bottom)
                    )
                    .frame(width: w * 0.18, height: w * 0.035)
                }
            }.offset(y: -h * 0.519)
            HStack(spacing: w * 0.028) {
                HStack(spacing: 3) {
                    ForEach(0..<9, id: \.self) { _ in
                        Capsule().fill(Color(white: 0.31)).frame(width: 3, height: w * 0.032)
                    }
                }
                Spacer()
                Circle().fill(running ? Color.purple : Color(white: 0.37))
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(.black.opacity(0.35)))
                    .shadow(color: running ? .purple : .clear, radius: 6)
                Button(action: start) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(
                                colors: running ? [.black, .gray] : [.gray, .black], startPoint: .top,
                                endPoint: .bottom)
                        )
                        .stroke(.black, lineWidth: 2)
                        .frame(width: 42, height: 22)
                        .overlay(Image(systemName: "power").font(.caption.bold()).foregroundStyle(.white))
                        .frame(width: 48, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("UV power switch")
                .disabled(!closed || running)
                .buttonStyle(.plain)
            }
            .frame(width: w * 0.93)
            .offset(y: h * 0.5 + w * 0.045)
        }
        .frame(width: w * 1.11, height: h + w * 0.17)
        .offset(y: w * 0.016)
    }
}

struct BoxLid: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(
                LinearGradient(
                    colors: [Color(white: 1), Color(red: 0.945, green: 0.944, blue: 0.929), Color(white: 0.84)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .strokeBorder(.white, lineWidth: 2)
            .overlay {
                RoundedRectangle(cornerRadius: 12).stroke(.black.opacity(0.08), lineWidth: 1.3).padding(13)
            }
            .overlay(alignment: .bottom) {
                Capsule().fill(
                    LinearGradient(colors: [.black, .gray, .black], startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 90, height: 13).padding(.bottom, 15)
            }
            .shadow(color: .black.opacity(0.32), radius: 5, y: 4)
    }
}

struct Runoff: View {
    let drop: CGPoint
    let order: Int
    let reduced: Bool
    @State private var fallen = false
    var body: some View {
        GeometryReader { g in
            let size = g.size
            let dx = sin(Double(order) * 4.28) * 0.115
            let d = 0.052 * CGFloat(order % 4 + 1)
            Capsule().fill(
                LinearGradient(
                    colors: [.clear, .white.opacity(0.34), .cyan.opacity(0.55)], startPoint: .top,
                    endPoint: .bottom)
            )
            .frame(width: CGFloat(2 + order % 3), height: size.height * d)
            .position(x: size.width * (drop.x + dx), y: size.height * (drop.y + (fallen ? 0.27 : 0.01)))
            .opacity(fallen ? 0 : 1)
            .onAppear {
                withAnimation(.easeIn(duration: reduced ? 0.1 : 0.66 + d)) { fallen = true }
            }
        }
        .allowsHitTesting(false)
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
