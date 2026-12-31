import CoreGraphics
import Foundation

/// All of the room is drawn in points. The artwork stays in a separate layer so moving
/// or resizing it never has to redraw the plaster, the oak grain or the leaves.
nonisolated struct WallRoom {
    let paint: WallPaint
    var ctx: CGContext { paint.ctx }

    func draw(in bounds: CGRect, shelf: CGFloat, visibleHeight: CGFloat) {
        guard bounds.width > 0, visibleHeight > 0 else { return }
        let width = bounds.width
        let unit = min(visibleHeight / 600, width / 620)
        var random = WallGrain(seed: 9842)
        paint.gradient(bounds, [0xfbfaf4, 0xe8e5de, 0xc2bfba], diagonal: true)
        ctx.saveGState()
        ctx.translateBy(x: width * 0.28, y: shelf * 0.64)
        ctx.rotate(by: 0.37)
        let span = max(width, bounds.height) * 2
        let daylight = Array(repeating: 0xfff8da, count: 6)
        let shade = Array(repeating: 0x555963, count: 6)
        for index in -2...1 {
            let x = CGFloat(index) * width * 0.32
            let pane = CGRect(x: x, y: -span, width: width * 0.32, height: span * 2)
            paint.gradient(
                pane, daylight, points: [0, 0.09, 0.18, 0.83, 0.91, 1], horizontal: true,
                opacity: [0, 0.068, 0.2, 0.21, 0.08, 0])
        }
        let shadow = CGRect(x: -span, y: -span, width: span * 2, height: span * 2)
        paint.gradient(
            shadow, shade, points: [0, 0.51, 0.525, 0.53, 0.555, 1],
            opacity: [0, 0, 0.083, 0.13, 0.073, 0.13])
        let right = CGRect(x: width * 0.28, y: -span, width: span, height: span * 2)
        paint.gradient(
            right, [0x45505e, 0x45505e, 0x45505e], points: [0, 0.046, 1],
            horizontal: true, opacity: [0, 0.09, 0.2])
        ctx.restoreGState()
        paint.texture(bounds, alpha: 0.048, size: 170)

        let top = shelf - 16 * unit
        paint.gradient(
            CGRect(x: 0, y: top - 45 * unit, width: width, height: 46 * unit),
            [0x67584e, 0x685649, 0x574236, 0x312318], points: [0, 0.68, 0.94, 1],
            opacity: [0, 0.05, 0.17, 0.29])
        let slab = CGRect(x: 0, y: top, width: width, height: 37 * unit)
        paint.gradient(
            slab, [0xae987c, 0xe1c9a9, 0xe9d3b5, 0xdcc09d, 0xf8e1be],
            points: [0, 0.12, 0.26, 0.95, 1])
        paint.wood(slab, random: &random, density: unit * 0.55)
        let lip = CGRect(x: 0, y: slab.maxY, width: width, height: 15 * unit)
        paint.gradient(lip, [0xf2d5b6, 0xc09972, 0xb38b61, 0x735438], points: [0, 0.09, 0.89, 1])
        paint.wood(lip, random: &random, density: unit)
        let front = CGRect(x: 0, y: lip.maxY, width: width, height: max(0, bounds.maxY - lip.maxY))
        paint.gradient(front, [0x332115, 0x896749, 0xba926a, 0xb08965], points: [0, 0.017, 0.081, 1])
        ctx.saveGState()
        ctx.translateBy(x: 0, y: bounds.maxY)
        ctx.rotate(by: -.pi / 2)
        let panel = CGRect(x: 0, y: 0, width: front.height, height: width)
        paint.wood(panel, random: &random, density: max(1, unit * 1.35))
        ctx.restoreGState()
        for side in [0.24, 0.76] {
            paint.fill(
                CGRect(x: side * width, y: front.minY, width: 2 * unit, height: front.height), 0x392310, 0.8)
        }

        ctx.saveGState()
        ctx.translateBy(x: min(width * 0.096, 114 * unit), y: shelf)
        ctx.scaleBy(x: unit, y: unit)
        vase(random: &random)
        ctx.restoreGState()
        ctx.saveGState()
        ctx.translateBy(x: width - min(width * 0.09, 120 * unit), y: shelf + 4 * unit)
        ctx.scaleBy(x: unit, y: unit)
        books()
        ctx.restoreGState()
    }

    private func ellipse(_ rect: CGRect, _ color: Int, _ alpha: CGFloat = 1) {
        ctx.setFillColor(WallPaint.rgb(color, alpha))
        ctx.fillEllipse(in: rect)
    }

    private func shade(scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: 6, y: 0)
        ctx.scaleBy(x: scale, y: 0.17)
        let tones = [
            WallPaint.rgb(0x2d1502, 0.77), WallPaint.rgb(0x38200d, 0.31),
            WallPaint.rgb(0x35220d, 0),
        ]
        if let color = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: tones as CFArray, locations: [0, 0.54, 1])
        {
            ctx.drawRadialGradient(
                color, startCenter: .zero, startRadius: 0,
                endCenter: .zero, endRadius: 57, options: [])
        }
        ctx.restoreGState()
    }

    private func vase(random: inout WallGrain) {
        shade(scale: 1.16)
        let vessel = CGMutablePath()
        vessel.move(to: CGPoint(x: -13, y: -108))
        vessel.addCurve(
            to: CGPoint(x: -25, y: -78), control1: CGPoint(x: -13, y: -86),
            control2: CGPoint(x: -12, y: -90))
        vessel.addCurve(
            to: CGPoint(x: -24, y: -2), control1: CGPoint(x: -44, y: -61),
            control2: CGPoint(x: -38, y: -13))
        vessel.addQuadCurve(to: CGPoint(x: 24, y: -2), control: CGPoint(x: 0, y: 4))
        vessel.addCurve(
            to: CGPoint(x: 25, y: -78), control1: CGPoint(x: 38, y: -13),
            control2: CGPoint(x: 44, y: -61))
        vessel.addCurve(
            to: CGPoint(x: 13, y: -108), control1: CGPoint(x: 12, y: -90),
            control2: CGPoint(x: 13, y: -86))
        vessel.closeSubpath()
        ctx.saveGState()
        ctx.addPath(vessel)
        ctx.clip()
        let rect = CGRect(x: -42, y: -110, width: 84, height: 116)
        paint.gradient(
            rect, [0xc4baa7, 0xf8f6e9, 0xfffef8, 0xe5ddce, 0xb6ada0, 0x928675, 0xe5d6be],
            points: [0, 0.112, 0.26, 0.45, 0.68, 0.85, 1], horizontal: true)
        paint.gradient(
            rect, [0x2e1d11, 0x9b8565, 0xfffcf7, 0xfdf7e2, 0x433528, 0x1c1007],
            points: [0, 0.15, 0.265, 0.53, 0.91, 1], opacity: [0.04, 0.15, 0.42, 0, 0.24, 0.65])
        paint.texture(rect, alpha: 0.092, size: 142)
        for _ in 0..<310 {
            let size = 0.16 + random.unit() * 0.86
            ellipse(
                CGRect(x: random.unit() * 80 - 40, y: random.unit() * -110, width: size, height: size),
                0x5b3e29, random.unit() * 0.45)
        }
        ctx.restoreGState()
        ellipse(CGRect(x: -13, y: -110, width: 26, height: 4), 0xfffdf3)
        ellipse(CGRect(x: -11.8, y: -109.4, width: 23.6, height: 2.5), 0x716858)
        for (endX, endY, curve) in [(-72.0, -231.0, -12.0), (14, -304, -27), (64, -221, 7), (92, -178, 8)] {
            let leafCount = Int(abs(endY + 108) / 16)
            let start = CGPoint(x: endX * 0.055, y: -108)
            let middle = CGPoint(x: curve, y: (endY - 117) / 2)
            let end = CGPoint(x: endX, y: endY)
            ctx.setLineWidth(1.4)
            ctx.setStrokeColor(WallPaint.rgb(0x4f4a33))
            ctx.move(to: start)
            ctx.addQuadCurve(to: end, control: middle)
            ctx.strokePath()
            for i in 0...leafCount {
                let t = 0.16 + 0.84 * CGFloat(i) / CGFloat(leafCount)
                let a = (1 - t) * (1 - t)
                let b = 2 * t * (1 - t)
                let c = t * t
                let sign: CGFloat = i.isMultiple(of: 2) ? 1 : -1
                let size = 0.5 + random.unit() * 0.75
                ctx.saveGState()
                ctx.translateBy(
                    x: start.x * a + middle.x * b + end.x * c, y: start.y * a + middle.y * b + end.y * c)
                ctx.rotate(by: -0.55 + random.unit() * 0.95 + 0.006 * endX)
                ctx.scaleBy(x: sign * size, y: size)
                let leaf = CGMutablePath()
                leaf.move(to: .zero)
                leaf.addQuadCurve(to: CGPoint(x: 27, y: -14), control: CGPoint(x: 5, y: -17))
                leaf.addQuadCurve(to: .zero, control: CGPoint(x: 16, y: 2))
                ctx.addPath(leaf)
                ctx.clip()
                let colors =
                    random.unit() > 0.4 ? [0xa4a888, 0x68704c, 0x3e4830] : [0x788264, 0x536044, 0x262f1e]
                paint.gradient(CGRect(x: 0, y: -17, width: 28, height: 20), colors, diagonal: true)
                ctx.setLineWidth(0.67)
                ctx.setStrokeColor(WallPaint.rgb(0xb6b991, 0.67))
                ctx.move(to: .zero)
                ctx.addQuadCurve(to: CGPoint(x: 26, y: -13), control: CGPoint(x: 12, y: -11))
                ctx.strokePath()
                ctx.restoreGState()
            }
        }
    }

    private func books() {
        shade(scale: 2.2)
        for (x, y, width, height, color) in [
            (-65.0, -14.0, 152.0, 14.0, 0xe8e0cd),
            (-68, -31, 143, 17, 0x595747), (-55, -43, 147, 12, 0xd4c7ad),
        ] {
            let rect = CGRect(x: x, y: y, width: width, height: height)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 2, cornerHeight: 2, transform: nil))
            ctx.clip()
            paint.gradient(rect, [0x302311, color, color, 0x443728], points: [0, 0.19, 0.84, 1])
            paint.fill(CGRect(x: x + 5, y: y, width: 1, height: height), 0x201b0d, 0.35)
            paint.fill(CGRect(x: x + 7, y: y, width: 0.8, height: height), 0xfffdf6, 0.33)
            for j in 0..<3 {
                paint.fill(
                    CGRect(
                        x: x + 18 + CGFloat(j) * 8, y: y + height * 0.38,
                        width: 5, height: height * 0.24), 0x987849, 0.64)
            }
            paint.texture(rect, alpha: 0.067, size: 154)
            ctx.restoreGState()
        }
        ellipse(CGRect(x: -53, y: -46, width: 143, height: 4.5), 0xfaf3e2)
    }
}
