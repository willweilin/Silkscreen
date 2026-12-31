import CoreGraphics

// Three separations for Earth in Sight. Gaps in the black stencil leave the
// station in the white of the paper. All three share one spherical horizon.
nonisolated enum Orbit {
    static func draw(_ c: CGContext, motif: Motif, angle: CGFloat) {
        c.saveGState()
        defer { c.restoreGState() }
        c.scaleBy(x: 1, y: 0.8)
        let area = CGRect(x: 0.077, y: 0.082, width: 0.846, height: 1.04)
        c.clip(to: area)
        let globe = CGRect(x: -0.80, y: 0.701, width: 2.38, height: 2.38)
        switch motif {
        case .orbit:
            c.fill(area)
            c.setBlendMode(.clear)
            c.fillEllipse(in: globe.insetBy(dx: -0.005, dy: -0.005))
            for i in 1...87 {
                let x = (CGFloat(i * i) * 0.23606).truncatingRemainder(dividingBy: 1)
                let y = (CGFloat(i) * 0.49475 + sin(CGFloat(i)) * 0.6).magnitude.truncatingRemainder(
                    dividingBy: 0.82)
                let r: CGFloat = i.isMultiple(of: 9) ? 0.0027 : 0.0012
                if hypot(x - 0.49, y - 0.407) > 0.289 {
                    c.fillEllipse(in: .init(x: x, y: y, width: 2 * r, height: 2 * r))
                }
            }
            c.translateBy(x: 0.49, y: 0.397)
            c.rotate(by: -0.446)
            c.scaleBy(x: 0.95, y: 0.657)
            // A double rim, six radial trusses, docking hub and glazed cabins.
            for plane in [1, 0] {
                c.saveGState()
                c.translateBy(x: -CGFloat(plane) * 0.015, y: CGFloat(plane) * 0.061)
                c.rotate(by: angle)
                c.setBlendMode(.clear)
                c.setLineWidth(plane == 1 ? 0.016 : 0.026)
                c.strokeEllipse(in: .init(x: -0.29, y: -0.29, width: 0.58, height: 0.58))
                c.setLineWidth(0.004)
                c.strokeEllipse(in: .init(x: -0.265, y: -0.265, width: 0.53, height: 0.53))
                for i in 0..<6 {
                    c.fill(CGRect(x: -0.006, y: 0, width: 0.012, height: 0.279))
                    c.fill(CGRect(x: -0.024, y: 0.228, width: 0.048, height: 0.046))
                    if i.isMultiple(of: 2) { c.fill(.init(x: -0.039, y: 0.271, width: 0.078, height: 0.039)) }
                    c.rotate(by: .pi / 3)
                }
                c.fillEllipse(in: .init(x: -0.057, y: -0.057, width: 0.114, height: 0.114))
                if plane == 0 {
                    c.setBlendMode(.normal)
                    c.fillEllipse(in: .init(x: -0.032, y: -0.032, width: 0.064, height: 0.064))
                    for i in 0..<84 {
                        c.fill(
                            .init(x: -0.004, y: 0.284, width: i.isMultiple(of: 7) ? 0.016 : 0.007, height: 0.009))
                        c.rotate(by: .pi / 42)
                    }
                }
                c.restoreGState()
            }
        case .ocean, .land:
            c.addEllipse(in: globe)
            c.clip()
            if motif == .ocean {
                c.fill(area)
                c.setBlendMode(.clear)
            }
            let coast: [[CGPoint]] = [
                [
                    .init(x: 0.01, y: 0.73), .init(x: 0.28, y: 0.696), .init(x: 0.386, y: 0.727),
                    .init(x: 0.33, y: 0.76), .init(x: 0.401, y: 0.789), .init(x: 0.341, y: 0.816),
                    .init(x: 0.306, y: 0.88), .init(x: 0.308, y: 0.92), .init(x: 0.354, y: 0.946),
                    .init(x: 0.28, y: 0.915), .init(x: 0.209, y: 0.846), .init(x: 0.18, y: 0.85),
                    .init(x: 0.13, y: 0.823),
                ],
                [
                    .init(x: 0.34, y: 0.955), .init(x: 0.431, y: 0.94), .init(x: 0.526, y: 0.967),
                    .init(x: 0.579, y: 1.031), .init(x: 0.528, y: 1.073), .init(x: 0.498, y: 1.19),
                    .init(x: 0.426, y: 1.188), .init(x: 0.419, y: 1.065), .init(x: 0.371, y: 1.039),
                ],
                [
                    .init(x: 0.713, y: 0.724), .init(x: 0.65, y: 0.8), .init(x: 0.799, y: 0.833),
                    .init(x: 0.67, y: 0.872), .init(x: 0.636, y: 0.964), .init(x: 0.729, y: 1.046),
                    .init(x: 0.809, y: 1.04), .init(x: 0.819, y: 1.19), .init(x: 1.03, y: 1.119),
                    .init(x: 1.044, y: 0.693),
                ],
            ]
            for shape in coast {
                c.move(to: shape[0])
                for i in shape.indices {
                    let a = shape[i]
                    let b = shape[(i + 1) % shape.count]
                    for step in 1...18 {
                        let t = CGFloat(step) / 18
                        let k = CGFloat(i * 13 + step)
                        c.addLine(
                            to: .init(
                                x: a.x + (b.x - a.x) * t + 0.007 * sin(k * 2.41),
                                y: a.y + (b.y - a.y) * t + 0.005 * cos(k * 4.17)))
                    }
                }
                c.closePath()
                c.fillPath()
            }
            c.setBlendMode(.clear)
            for i in 0..<15 {
                let y = 0.757 + CGFloat(i) * 0.026
                let x = 0.56 + 0.4 * sin(CGFloat(i) * 2.56)
                c.move(to: .init(x: x - 0.15, y: y + 0.022))
                c.addQuadCurve(to: .init(x: x + 0.16, y: y), control: .init(x: x, y: y - 0.023))
                c.addQuadCurve(to: .init(x: x - 0.15, y: y + 0.022), control: .init(x: x, y: y + 0.004))
                c.fillPath()
            }
        default: break
        }
    }
}
