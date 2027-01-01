import SwiftUI

// All coordinates refer to the opening in the frame, never to a display or a viewport.
nonisolated enum Motif: String, CaseIterable, Identifiable, Codable, Sendable {
    case orbit = "Earth in Sight"
    case ocean = "Oceans"
    case land = "Continents"
    case sun = "Sun"
    case waves = "Waves"
    case sprig = "Sprig"
    case spark = "Spark"
    case blank = "Blank"
    var id: String { rawValue }

    func draw(_ c: CGContext, angle: CGFloat = 0) {
        var seed: UInt32 = 977
        func jitter() -> CGFloat {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return CGFloat(seed >> 8) / 16_777_216 - 0.5
        }
        func polygon(_ pts: [CGPoint]) {
            c.addLines(between: pts)
            c.closePath()
            c.fillPath()
        }
        switch self {
        case .orbit, .ocean, .land: Orbit.draw(c, motif: self, angle: angle)
        case .sun:
            // A nick in the right edge and a wobbly hand-cut circumference.
            var points: [CGPoint] = []
            for i in 0..<1250 {
                let a = CGFloat(i) * .pi * 2 / 1250
                let nick = max(0, 1 - abs(a - 5.83) * 22)
                let r = 0.293 + 0.0025 * sin(a * 5) + 0.0015 * sin(a * 23) + 0.002 * jitter() - nick * 0.008
                points.append(CGPoint(x: 0.50 + cos(a) * r, y: 0.386 + sin(a) * r * 0.8))
            }
            polygon(points)
            c.saveGState()
            c.setBlendMode(.clear)
            for (index, y) in [0.544, 0.576, 0.603].enumerated() {
                let x: CGFloat = index == 1 ? 0.41 : 0.18
                let w: CGFloat = index == 1 ? 0.46 : 0.39
                polygon([
                    .init(x: x, y: y), .init(x: x + w, y: y + 0.003), .init(x: x + w, y: y + 0.006),
                    .init(x: x, y: y + 0.009),
                ])
            }
            c.restoreGState()
        case .waves:
            // Separate, slightly broken brayer strokes. The gaps describe the reflection.
            func stroke(_ l: CGFloat, _ r: CGFloat, _ y: CGFloat, _ thickness: CGFloat) {
                let phase = jitter() * 6
                let slope = jitter() * 0.009
                var upper: [CGPoint] = []
                var lower: [CGPoint] = []
                let n = Int((r - l) * 860)
                for i in 0...n {
                    let t = CGFloat(i) / CGFloat(n)
                    let x = l + t * (r - l)
                    let m = y + slope * t + 0.002 * sin(31 * x + phase) + 0.001 * sin(66 * x)
                    let k = min(1, min(t, 1 - t) * 9)
                    let d = thickness * (0.44 + 0.07 * sin(x * 50) + 0.055 * jitter()) * (0.62 + 0.38 * k)
                    let fray = 0.002 + (1 - k) * 0.012
                    upper.append(.init(x: x + fray * jitter(), y: m - d + 0.003 * jitter()))
                    lower.append(.init(x: x + fray * jitter(), y: m + d + 0.003 * jitter()))
                }
                polygon(upper + lower.reversed())
                for _ in 0..<20 {
                    let x = (jitter() < 0 ? l : r) + jitter() * 0.044
                    let h = y + jitter() * thickness
                    c.fill(CGRect(x: x, y: h, width: 0.002 + abs(jitter()) * 0.027, height: 0.0009))
                }
            }
            let rows: [[CGFloat]] = [
                [0.103, 0.437, 0.526, 0.012], [0.482, 0.897, 0.524, 0.014],
                [0.099, 0.344, 0.551, 0.026], [0.372, 0.625, 0.549, 0.011], [0.684, 0.892, 0.552, 0.023],
                [0.11, 0.527, 0.581, 0.021], [0.565, 0.90, 0.583, 0.026],
                [0.096, 0.358, 0.615, 0.031], [0.401, 0.478, 0.613, 0.012], [0.506, 0.893, 0.616, 0.022],
                [0.109, 0.442, 0.653, 0.031], [0.472, 0.652, 0.648, 0.013], [0.682, 0.89, 0.651, 0.033],
                [0.098, 0.224, 0.688, 0.022], [0.235, 0.508, 0.685, 0.016], [0.536, 0.9, 0.685, 0.027],
                [0.101, 0.371, 0.725, 0.04], [0.408, 0.574, 0.718, 0.015], [0.59, 0.884, 0.723, 0.033],
                [0.126, 0.225, 0.755, 0.01], [0.249, 0.61, 0.761, 0.025], [0.619, 0.89, 0.76, 0.028],
                [0.1, 0.487, 0.797, 0.025], [0.527, 0.898, 0.798, 0.032],
                [0.108, 0.285, 0.826, 0.009], [0.306, 0.896, 0.832, 0.02],
            ]
            for row in rows { stroke(row[0], row[1], row[2], row[3]) }
        case .sprig:
            c.setLineWidth(0.015)
            c.move(to: .init(x: 0.32, y: 0.84))
            c.addQuadCurve(to: .init(x: 0.57, y: 0.31), control: .init(x: 0.54, y: 0.6))
            c.strokePath()
            for i in 0..<7 {
                let t = CGFloat(i) / 7
                let x = 0.32 + t * (0.44 - t * 0.19)
                let y = 0.84 - t * (0.48 + t * 0.05)
                let dir: CGFloat = i % 2 == 0 ? 1 : -1
                c.move(to: .init(x: x, y: y))
                let dx = dir * (0.31 - t * 0.08)
                c.addQuadCurve(to: .init(x: x + dx, y: y - 0.16), control: .init(x: x + 0.18 * dir, y: y - 0.004))
                c.addQuadCurve(to: .init(x: x, y: y), control: .init(x: x + 0.05 * dir, y: y - 0.18))
                c.fillPath()
            }
            c.fillEllipse(in: .init(x: 0.488, y: 0.135, width: 0.185, height: 0.148))
        case .spark:
            var pts: [CGPoint] = []
            for i in 0..<30 {
                let a = CGFloat(i) * .pi / 15
                let r: CGFloat = (i.isMultiple(of: 2) ? 0.378 : 0.19) + 0.065 * jitter()
                pts.append(.init(x: 0.5 + cos(a) * r, y: 0.5 + sin(a) * r * 0.8))
            }
            polygon(pts)
        case .blank: break
        }
    }
}

nonisolated struct Mark: Codable, Sendable, Equatable {
    var points: [CGPoint]
    var width: CGFloat
    var ellipse = false

    // Absent on earlier films and signatures, whose original paths stay unchanged.
    enum Brush: String, Codable, Sendable { case technical, erase, fountain }
    var brush: Brush?
    var radii: [CGFloat]?

    mutating func pressure(_ force: CGFloat?, velocity: CGFloat = 0) {
        guard brush == .technical || brush == .fountain else { return }
        let f = min(1, max(0, ((force ?? 0.72) - 0.47) / 0.53))
        let radius =
            brush == .fountain
            ? (0.62 + 0.84 * f) / (1 + min(0.60, velocity * 0.085))
            : 0.89 + 0.22 * f
        if radii == nil { radii = [] }
        let last = radii?.last ?? radius
        radii?.append(0.55 * last + 0.45 * radius)
    }

    mutating func sample(_ point: CGPoint, zoom: CGFloat) {
        guard let end = points.last else { return }
        if ellipse {
            points = [points[0], point]
            return
        }
        // A short stabilizer in view space. Smaller motions at high magnification
        // get the same control as a long stroke on the whole sheet.
        let dx = point.x - end.x
        let dy = point.y - end.y
        let distance = hypot(dx, dy * 1.25) * zoom
        guard distance > 0.00024 else { return }
        let gain = brush == .technical ? min(1, 0.17 + distance * 41) : 1
        points.append(CGPoint(x: end.x + dx * gain, y: end.y + dy * gain))
    }

    var path: CGPath {
        let p = CGMutablePath()
        guard let a = points.first, let b = points.last else { return p }
        if ellipse {
            let r = CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y).standardized
            p.addEllipse(
                in: r.width < 0.01 && r.height < 0.01
                    ? CGRect(x: a.x - 0.04, y: a.y - 0.032, width: 0.08, height: 0.064) : r)
        } else if brush != nil {
            // Work in units of film width for a circular nib in every direction.
            func nib(_ v: CGPoint) -> CGPoint { CGPoint(x: v.x, y: v.y * 1.25) }
            p.move(to: nib(a))
            if brush == .erase {
                for point in points.dropFirst() { p.addLine(to: nib(point)) }
                return p
            }
            if points.count > 2 {
                for i in 1..<(points.count - 1) {
                    let v = nib(points[i])
                    let next = nib(points[i + 1])
                    let mid = CGPoint(x: (v.x + next.x) / 2, y: (v.y + next.y) / 2)
                    p.addQuadCurve(to: mid, control: v)
                }
            }
            p.addLine(to: nib(b))
        } else {
            p.addLines(between: points)
            if points.count == 1 { p.addLine(to: CGPoint(x: a.x + 0.0001, y: a.y)) }
        }
        return p
    }

    func draw(_ ctx: CGContext, preview: Bool = false) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        if brush == .erase && !preview { ctx.setBlendMode(.clear) }
        if brush != nil {
            ctx.scaleBy(x: 1, y: 0.8)
            if let radii, !radii.isEmpty {
                depositInk(ctx, radii: radii)
                return
            }
            if points.count == 1, let dot = points.first {
                ctx.fillEllipse(
                    in: CGRect(x: dot.x - width / 2, y: dot.y * 1.25 - width / 2, width: width, height: width))
                return
            }
        }
        ctx.addPath(path)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        if ellipse { ctx.fillPath() } else { ctx.strokePath() }
    }
    // Quadratic midpoint interpolation and a rounded, slightly flexible nib.
    // The signing nib has a stronger change in line weight and a tapered exit.
    private func depositInk(_ c: CGContext, radii: [CGFloat]) {
        guard let first = points.first else { return }
        func nib(_ p: CGPoint) -> CGPoint { .init(x: p.x, y: p.y * 1.25) }
        var start = nib(first)
        let base = width * radii[0]
        if points.count == 1 {
            c.fillEllipse(in: .init(x: start.x - base / 2, y: start.y - base / 2, width: base, height: base))
            return
        }
        c.setLineCap(.round)
        for i in 1..<points.count {
            let ctrl = nib(points[i])
            let following = nib(points[min(points.count - 1, i + 1)])
            let end = CGPoint(x: (ctrl.x + following.x) / 2, y: (ctrl.y + following.y) / 2)
            var thickness = width * radii[min(i, radii.count - 1)]
            if brush == .fountain {
                let slope = abs(end.y - start.y) / max(0.00001, hypot(end.x - start.x, end.y - start.y))
                let taper = min(1, 0.28 + CGFloat(min(i, points.count - i)) * 0.23)
                thickness *= (0.74 + 0.54 * slope) * taper
            }
            c.setLineWidth(thickness)
            c.move(to: start)
            c.addQuadCurve(to: end, control: ctrl)
            c.strokePath()
            start = end
        }
    }
}

nonisolated struct Film: Codable, Sendable {
    var motif: Motif = .sun
    var marks: [Mark] = []
    var offset: CGPoint = .zero
    var angle: CGFloat = 0
    var plate: PhotoPlate?
    var raster: PixelFilm?
    var empty: Bool {
        raster?.empty ?? (plate == nil && motif == .blank && !marks.contains { $0.brush != .erase })
    }

    func paint(_ c: CGContext) {
        c.setFillColor(gray: 0.055, alpha: 1)
        c.setStrokeColor(gray: 0.055, alpha: 1)
        if let raster {
            if let image = raster.mask() { PixelFilm.draw(image, in: c) }
            return
        }
        plate?.paint(c)
        motif.draw(c, angle: angle)
        for mark in marks { mark.draw(c) }
    }
    func mask(_ height: Int = 1000, placed: Bool = true) -> CGImage {
        let w = Int((Double(height) * 0.8).rounded())
        let c = CGContext(
            data: nil, width: w, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: CGFloat(height))
        c.scaleBy(x: CGFloat(w), y: -CGFloat(height))
        if placed { c.translateBy(x: offset.x, y: offset.y) }
        c.clip(to: CGRect(x: 0, y: 0, width: 1, height: 1))
        paint(c)
        return c.makeImage()!
    }
}

nonisolated struct Pigment: Hashable, Codable, Sendable {
    var name: String
    var rgb: UInt32
    static let red = Pigment(name: "Vermilion", rgb: 0xE43D30)
    static let blue = Pigment(name: "Ultramarine", rgb: 0x2645B8)
    static let all = [
        red, blue, Pigment(name: "Sunflower", rgb: 0xF5BE28),
        Pigment(name: "Forest", rgb: 0x17634B), Pigment(name: "Magenta", rgb: 0xCF276C),
        Pigment(name: "Carbon black", rgb: 0x202020),
    ]
    var color: Color {
        Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }

}

extension Color {
    static let studioRed = Color(red: 200 / 255, green: 71 / 255, blue: 67 / 255)
    static let graphite = Color(white: 0.145)
}
