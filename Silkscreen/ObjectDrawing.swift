import CoreGraphics
import Foundation

// Coordinates use a top-left origin. Static surfaces are drawn once, independently
// of the moving ink, lid, blade and shadows.
nonisolated struct ToolTint: ExpressibleByIntegerLiteral, Sendable {
    let rgb: Int
    var alpha: CGFloat = 1

    init(integerLiteral value: Int) { rgb = value }
    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
        func byte(_ x: CGFloat) -> Int { Int(min(255, max(0, x * 255)).rounded()) }
        rgb = byte(r) << 16 | byte(g) << 8 | byte(b)
    }
    var color: CGColor {
        CGColor(red: component(16), green: component(8), blue: component(0), alpha: alpha)
    }
    private func component(_ shift: Int) -> CGFloat { CGFloat((rgb >> shift) & 255) / 255 }

    var label: ToolTint {
        let value = 0.21 * component(16) + 0.72 * component(8) + 0.07 * component(0)
        return value > 0.72 ? 0x29241d : 0xffffff
    }

    func opacity(_ x: CGFloat) -> ToolTint {
        var copy = self
        copy.alpha *= x
        return copy
    }

    /// Negative values approach black, positive values approach white.
    func light(_ x: CGFloat) -> ToolTint {
        func map(_ c: CGFloat) -> CGFloat { c * (1 - abs(x)) + max(0, x) }
        return ToolTint(map(component(16)), map(component(8)), map(component(0))).opacity(alpha)
    }
}

nonisolated extension CGPath {
    static func toolBox(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> CGPath {
        CGPath(
            roundedRect: CGRect(x: x, y: y, width: w, height: h),
            cornerWidth: r, cornerHeight: r, transform: nil)
    }

    static func toolOval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }
}

nonisolated extension CGMutablePath {
    func line(_ x: CGFloat, _ y: CGFloat) { addLine(to: CGPoint(x: x, y: y)) }
    func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ e: CGFloat, _ f: CGFloat) {
        addCurve(to: CGPoint(x: e, y: f), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
    }
}

nonisolated final class ToolDrawing {
    let ctx: CGContext
    let white: ToolTint = 0xffffff
    let black: ToolTint = 0x000000
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private var seed: UInt64 = 37

    static func render(
        width: CGFloat, height: CGFloat, pixels: Int,
        draw: (ToolDrawing) -> Void
    ) -> CGImage? {
        let rows = max(1, Int((CGFloat(pixels) * height / width).rounded()))
        guard
            let c = CGContext(
                data: nil, width: pixels, height: rows, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.translateBy(x: 0, y: CGFloat(rows))
        c.scaleBy(x: CGFloat(pixels) / width, y: -CGFloat(rows) / height)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        draw(ToolDrawing(context: c))
        return c.makeImage()
    }

    private init(context: CGContext) { ctx = context }

    // Seeded so that a screw, line of grain or fleck stays put across redraws.
    func between(_ low: CGFloat, _ high: CGFloat) -> CGFloat {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1
        return low + CGFloat(seed >> 40) / 16_777_216 * (high - low)
    }

    func shape(_ x: CGFloat, _ y: CGFloat, _ body: (CGMutablePath) -> Void) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x, y: y))
        body(p)
        return p
    }

    func group(clip: CGPath? = nil, _ draw: () -> Void) {
        ctx.saveGState()
        if let clip {
            ctx.addPath(clip)
            ctx.clip()
        }
        draw()
        ctx.restoreGState()
    }

    func fill(_ path: CGPath, _ tint: ToolTint) {
        ctx.setFillColor(tint.color)
        ctx.addPath(path)
        ctx.fillPath()
    }

    func stroke(_ path: CGPath, _ tint: ToolTint, _ width: CGFloat = 1) {
        ctx.setLineWidth(width)
        ctx.setStrokeColor(tint.color)
        ctx.addPath(path)
        ctx.strokePath()
    }

    func line(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat, _ tint: ToolTint, _ w: CGFloat = 1) {
        stroke(shape(x, y) { $0.line(u, v) }, tint, w)
    }

    func gloss(
        _ path: CGPath, _ colors: [ToolTint], _ points: [CGFloat]? = nil,
        across: Bool = false, region: CGRect? = nil
    ) {
        let r = region ?? path.boundingBoxOfPath
        gradient(
            path, colors, points, from: r.origin,
            to: CGPoint(x: across ? r.maxX : r.minX, y: across ? r.minY : r.maxY))
    }

    func gradient(
        _ path: CGPath, _ colors: [ToolTint], _ points: [CGFloat]? = nil,
        from: CGPoint, to: CGPoint
    ) {
        guard
            let grad = CGGradient(
                colorsSpace: space, colors: colors.map(\.color) as CFArray,
                locations: points)
        else { return }
        group(clip: path) {
            ctx.drawLinearGradient(
                grad, start: from, end: to,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }

    func sunStamp(_ center: CGPoint, width: CGFloat, tone: ToolTint) {
        group {
            ctx.translateBy(x: center.x, y: center.y)
            ctx.scaleBy(x: width / 48, y: width / 48)
            group(clip: .toolBox(-24, -20, 48, 21)) {
                fill(.toolOval(0, -2, 16, 16), tone)
            }
            for i in 0..<3 {
                let y = CGFloat(6 + i * 5)
                let x = CGFloat(22 - i * 5)
                stroke(
                    shape(-x, y) {
                        $0.curve(-x / 2, y - 4, x / 2, y + 4, x, y - 1)
                    }, tone, 2.7)
            }
        }
    }

    func fastener(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, angle: CGFloat) {
        group {
            ctx.translateBy(x: x, y: y)
            ctx.scaleBy(x: radius / 10, y: radius / 10)
            let ring = CGPath.toolOval(0, 0, 12, 12)
            gloss(ring, [0x53321c, 0x885a38, 0xffe5be])
            fill(.toolOval(0, 0, 10.8, 10.8), 0x382b22)
            let head = CGPath.toolOval(0, 0, 9.8, 9.8)
            gradient(
                head, [0x665a4e, 0xfffdf5, 0xd2ccc2, 0x968d81, 0xfdfdf3, 0x49453d],
                [0, 0.1, 0.27, 0.59, 0.84, 1],
                from: CGPoint(x: -7, y: -7), to: CGPoint(x: 7, y: 7))
            stroke(.toolOval(0, 0, 8.3, 8.3), white.opacity(0.48), 0.7)
            ctx.rotate(by: angle)
            line(-7.3, 0.9, 7.3, 0.9, white.opacity(0.8), 2.7)
            line(-7.5, 0, 7.5, 0, 0x403d37, 2.5)
            line(-7.2, -0.5, 7.2, -0.5, 0x181918, 1.2)
        }
    }

    // Narrow bands follow the same undulating growth rings as the pores.
    func grain(span: CGFloat, depth: CGFloat) {
        let dark: ToolTint = 0x572603
        let pale: ToolTint = 0xffefcf
        let phase = between(0, 6.3)
        let center = between(span * 0.15, span * 0.84)
        let knot = between(0.3, 0.7) * depth
        func ring(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            let dx = (x - center) / 122
            let dy = (y - knot) / 36
            return y + (y - knot) * 0.64 * exp(-dx * dx - dy * dy)
                + sin(x / 117 + phase + y / 62) * 2 + sin(x / 57 + y / 31) * 0.8
        }
        for _ in 0..<Int(depth * 1.8) {
            let y = between(-9, depth + 9)
            let start = between(-span * 0.4, span)
            let end = start + between(span * 0.12, span * 1.4)
            let weight = between(0.4, 2.5)
            let path = shape(start, ring(start, y)) { p in
                for x in stride(from: start + 22, through: end, by: 22) {
                    p.line(x, ring(x, y) + between(-0.34, 0.34))
                }
            }
            stroke(path, (between(0, 1) > 0.43 ? pale : dark).opacity(between(0.02, 0.145)), weight)
        }
        for _ in 0..<Int(span * depth * 0.024) {
            let x = between(0, span)
            let y = between(-5, depth + 5)
            let u = x + between(1, 13)
            let tint = (between(0, 1) > 0.49 ? pale : dark).opacity(between(0.05, 0.29))
            line(x, ring(x, y), u, ring(u, y), tint, between(0.4, 1.3))
        }
    }

    func frame(height h: CGFloat) {
        let wood = CGMutablePath()
        wood.addPath(.toolBox(0, 0, 1000, h, 6))
        wood.addPath(.toolBox(70, 70, 860, h - 140))
        group {
            ctx.addPath(wood)
            ctx.clip(using: .evenOdd)
            // An opaque undercoat closes subpixel gaps between the mitres.
            fill(.toolBox(0, 0, 1000, h), 0x785332)
            // Each rail runs clockwise from its own top-left corner.
            for side in 0..<4 {
                group {
                    ctx.translateBy(x: (side == 1 || side == 2) ? 1000 : 0, y: side > 1 ? h : 0)
                    ctx.rotate(by: CGFloat(side) * .pi / 2)
                    let length: CGFloat = side.isMultiple(of: 2) ? 1000 : h
                    let rail = shape(0, 0) {
                        $0.line(length, 0)
                        $0.line(length - 70, 70)
                        $0.line(70, 70)
                        $0.closeSubpath()
                    }
                    let bright = side == 0 || side == 3
                    group(clip: rail) {
                        let oak: [ToolTint] = [
                            0x886346, 0xf8e1bf, 0xe7c498, 0xe3bc90, 0xdbae7d,
                            0xeac79d, 0xf5d6ad, 0xae774a, 0x8e603c, 0x573920,
                        ]
                        gloss(
                            rail, bright ? oak : oak.map { $0.light(-0.048) },
                            [0, 0.03, 0.09, 0.2, 0.53, 0.83, 0.89, 0.93, 0.96, 1])
                        grain(span: length, depth: 70)
                        if bright {
                            line(0, 2, length, 2, white.opacity(0.45), 1.4)
                            line(0, 69, length, 69, black.opacity(0.26), 2.4)
                        } else {
                            line(0, 3, length, 3, black.opacity(0.27), 5)
                            line(0, 65, length, 65, white.opacity(0.55), 4.5)
                        }
                        line(0, 0, 70, 70, 0x795332, 3)
                        line(3, 0, 73, 70, white.opacity(0.46), 1.5)
                    }
                    fastener(94, 34, 8.8, angle: between(-1.7, 1.7))
                    fastener(length - 94, 34, 8.8, angle: between(-1.7, 1.7))
                }
            }
            // Two graphite witness marks identify this screen at every station.
            for x: CGFloat in [153, 165] {
                for pass in 0..<3 {
                    let n = CGFloat(pass) * 0.7
                    let lead: ToolTint = 0x443d37
                    line(
                        x + n, h - 32, x + n + 9, h - 59 + between(-3, 3),
                        lead.opacity(0.64), between(0.85, 1.65))
                }
            }
        }
    }
}
