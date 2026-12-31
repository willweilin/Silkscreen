import CoreGraphics
import Foundation

nonisolated extension ToolDrawing {
    // MARK: - Squeegee, in a 1000 × 250 space

    func handle() {
        let grip = shape(22, 0) { p in
            p.line(978, 0)
            p.curve(1000, 0, 1003, 21, 997, 44)
            p.curve(994, 56, 986, 61, 987, 78)
            p.curve(988, 96, 1000, 93, 1000, 114)
            p.line(1000, 156)
            p.curve(1000, 164, 995, 169, 989, 169)
            p.line(11, 169)
            p.curve(5, 169, 0, 164, 0, 156)
            p.line(0, 114)
            p.curve(0, 93, 12, 96, 13, 78)
            p.curve(14, 61, 6, 56, 3, 44)
            p.curve(-3, 21, 0, 0, 22, 0)
            p.closeSubpath()
        }
        group(clip: grip) {
            // Rolled top, hollowed grip, then the broad flat clamping the rubber.
            gloss(
                grip,
                [
                    0x5a321c, 0xd8a773, 0xf3cd93, 0xf9d8a9, 0xe9b87f, 0xcf9150, 0x9e5a29,
                    0x794624, 0xaa6a38, 0xe4ab72, 0xffdcaa, 0xdfab73, 0xd29a63, 0xa96438,
                    0x65391f, 0x3e2318,
                ],
                [
                    0, 0.028, 0.082, 0.14, 0.236, 0.327, 0.425, 0.474, 0.51, 0.583, 0.616,
                    0.67, 0.913, 0.936, 0.98, 1,
                ])
            grain(span: 1000, depth: 168)
            gloss(
                grip,
                [
                    black.opacity(0.33), white.opacity(0.25), white.opacity(0), white.opacity(0.05),
                    black.opacity(0.08), black.opacity(0.46),
                ],
                [0, 0.008, 0.035, 0.24, 0.981, 1], across: true)
            line(14, 105, 986, 105, white.opacity(0.44), 1.5)
            line(9, 157, 990, 157, white.opacity(0.4), 1.5)
            let stain: ToolTint = 0x662d13
            stroke(grip, stain.opacity(0.6), 3)
            sunStamp(CGPoint(x: 500, y: 132), width: 43, tone: white.opacity(0.44))
            sunStamp(CGPoint(x: 500, y: 131), width: 43, tone: stain.opacity(0.73))
            for x: CGFloat in [64, 332, 668, 936] {
                fastener(x, 132, 12, angle: between(-0.8, 1.2))
            }
        }
    }

    func rubber() {
        let rubber = CGPath.toolBox(11, 134, 978, 112, 4)
        gloss(
            rubber,
            [
                0x122422, 0x071715, 0x102823, 0x225147, 0x275649, 0x356859,
                0x659384, 0x18342f, 0x091f1c,
            ],
            [0, 0.3, 0.35, 0.49, 0.62, 0.901, 0.932, 0.944, 1])
        group(clip: rubber) {
            gloss(
                rubber,
                [
                    white.opacity(0.25), white.opacity(0), black.opacity(0.16), white.opacity(0.04),
                    black.opacity(0.12), black.opacity(0.45),
                ],
                [0, 0.007, 0.19, 0.74, 0.993, 1], across: true)
            for _ in 0..<270 {
                let x = between(11, 988)
                let y = between(184, 240)
                line(x, y, x + between(-0.9, 0.9), y + between(0.8, 18), white.opacity(between(0, 0.09)), 0.8)
            }
        }
        stroke(rubber, black.opacity(0.53), 1.5)
    }

    func bladeInk(_ ink: ToolTint) {
        let top = shape(13, 244) { p in
            p.curve(29, 241, 32, 225, 69, 228)
            p.curve(104, 231, 121, 215, 204, 219)
            p.curve(263, 221, 259, 233, 292, 232)
            p.curve(324, 231, 349, 235, 379, 226)
            p.curve(436, 204, 456, 213, 500, 219)
            p.curve(543, 224, 586, 222, 634, 212)
            p.curve(713, 196, 710, 222, 789, 223)
            p.curve(833, 224, 872, 202, 908, 209)
            p.curve(936, 218, 938, 235, 959, 231)
            p.curve(968, 228, 985, 232, 987, 245)
        }
        let bead = top.mutableCopy()!
        bead.curve(928, 252, 882, 241, 829, 247)
        bead.curve(739, 251, 682, 246, 609, 247)
        bead.curve(431, 253, 378, 241, 285, 247)
        bead.curve(240, 250, 175, 245, 123, 247)
        bead.curve(83, 248, 39, 250, 13, 244)
        stroke(top, black.opacity(0.4), 3)
        gloss(
            bead, [ink.light(-0.26), ink.light(0.1), ink, ink.light(-0.04), ink.light(-0.31)],
            [0, 0.21, 0.45, 0.8, 1])
        group(clip: bead) {
            ctx.translateBy(x: 0, y: 3)
            stroke(top, ink.light(0.32), 3.5)
            ctx.translateBy(x: 0, y: 3.3)
            stroke(top, ink.light(0.11), 4.7)
        }
        for (x, y) in [(162, 224), (416, 221), (649, 214), (864, 216), (888, 214)] {
            fill(.toolOval(CGFloat(x), CGFloat(y), 11, 1.4), white.opacity(0.6))
        }
        for _ in 0..<31 {
            let x = between(93, 947)
            let y = between(189, 229)
            let r = between(0.7, 3.5)
            fill(.toolOval(x, y, r, r * between(0.64, 1.4)), ink)
            fill(.toolOval(x - 0.5, y - r * 0.4, r * 0.42, r * 0.19), white.opacity(0.55))
        }
    }

    // MARK: - Scoop coater, 1000 × 166.67

    func trough() {
        let metal = CGPath.toolBox(12, 1, 976, 161, 5)
        gloss(
            metal,
            [
                0x4b5358, 0xf1f3f3, 0xc9cfcf, 0x525960, 0xa7aeaf, 0xe3e4e2, 0xfcfdfc,
                0xb6bcbf, 0x81888b, 0x727a80, 0x434d55, 0xf6f7f6, 0x888f92, 0x3e4248,
            ],
            [0, 0.02, 0.04, 0.053, 0.26, 0.45, 0.52, 0.67, 0.78, 0.88, 0.916, 0.94, 0.973, 1])
        gloss(
            metal,
            [
                black.opacity(0.42), white.opacity(0.25), white.opacity(0), black.opacity(0.18),
                white.opacity(0.3), black.opacity(0.4),
            ], [0, 0.15, 0.28, 0.69, 0.85, 1], across: true)
        for _ in 0..<370 {
            let x = between(12, 886)
            let y = between(32, 144)
            line(
                x, y, min(982, x + between(18, 511)), y,
                (between(0, 1) > 0.46 ? black : white).opacity(between(0.012, 0.09)), between(0.2, 1.2))
        }
        for x: CGFloat in [0, 965] {
            let cap = CGPath.toolBox(x, 0, 35, 166, 9)
            gloss(
                cap, [0x20282b, 0x6f7577, 0x454c50, 0x35393b, 0x242526, 0x111619],
                [0, 0.052, 0.29, 0.41, 0.94, 1])
            gloss(
                cap, [white.opacity(0.03), white.opacity(0.31), white.opacity(0), black.opacity(0.3)],
                [0, 0.11, 0.26, 1], across: true)
            stroke(cap, black.opacity(0.52), 1.5)
            for i in 0..<6 {
                let y = CGFloat(i) * 10 + 78
                line(x + 9, y, x + 26, y, black.opacity(0.6), 4)
                line(x + 9, y + 2, x + 26, y + 2, white.opacity(0.24), 2.5)
            }
        }
    }

    func coating() {
        let edge = shape(35, 5) { p in
            p.line(965, 5)
            p.line(965, 41)
            p.curve(899, 34, 829, 56, 681, 48)
            p.curve(551, 42, 323, 53, 189, 46)
            p.curve(103, 39, 63, 50, 35, 40)
            p.closeSubpath()
        }
        gloss(
            edge, [0x023f44, 0x28b4ab, 0x099792, 0x037976, 0x01575a, 0x1ab6b4],
            [0, 0.08, 0.28, 0.81, 0.91, 1])
        stroke(edge, black.opacity(0.23), 2)
        line(43, 9, 957, 9, white.opacity(0.5), 2.8)
        for _ in 0..<21 {
            let x = between(45, 919)
            let y = between(13, 38)
            fill(.toolOval(x, y, between(1, 4), 1.2), white.opacity(between(0.15, 0.7)))
        }
    }

    // MARK: - Ink pot with nested well and ribbed cap, 360 × 360

    private func potRing(_ r: CGFloat, _ colors: [ToolTint]) {
        gradient(
            .toolOval(180, 180, r, r), colors,
            from: CGPoint(x: 180 - r * 0.59, y: 180 - r * 0.8),
            to: CGPoint(x: 180 + r * 0.59, y: 180 + r * 0.8))
    }

    func inkwell(_ ink: ToolTint) {
        potRing(178, [0xbab9b2, 0xf7f7ef, 0xcac9c6, 0xa7a6a3, 0x77766e])
        potRing(174, [0xffffff, 0xd6d6d0, 0xaba9a6])
        potRing(165, [0x827e78, 0xb9b9b2, 0x84837f, 0xffffff])
        potRing(160, [0xfdfdf9, 0xfaf9f5, 0xd0cfca])
        potRing(153, [0x504638, 0x827f77, 0xa49f97, 0xefede5])
        potRing(141, [ink.light(-0.64), ink.light(-0.46), ink.light(-0.23), ink.light(0.1)])
        potRing(132, [ink.light(-0.27), ink.light(0.06), ink, ink.light(-0.15), ink.light(-0.02)])
        group(clip: .toolOval(180, 180, 132, 132)) {
            let fold = shape(67, 270) { p in
                p.curve(31, 165, 104, 92, 215, 97)
                p.curve(275, 99, 290, 83, 307, 59)
                p.curve(285, 145, 219, 151, 167, 171)
                p.curve(122, 188, 113, 288, 67, 270)
            }
            gradient(
                fold, [ink.light(-0.43), ink.light(0.1), ink, ink.light(-0.19)],
                from: .init(x: 137, y: 80), to: .init(x: 192, y: 186))
            let wave = shape(83, 290) { p in
                p.curve(107, 211, 136, 201, 188, 196)
                p.curve(263, 188, 294, 151, 322, 112)
                p.curve(331, 196, 271, 265, 207, 296)
                p.curve(154, 321, 114, 312, 83, 290)
            }
            gradient(
                wave, [ink.light(-0.21), ink.light(0.12), ink, ink.light(-0.08), ink],
                from: .init(x: 159, y: 178), to: .init(x: 213, y: 298))
            fill(
                shape(85, 163) { p in
                    p.curve(114, 106, 174, 100, 223, 106)
                    p.curve(164, 109, 122, 114, 85, 163)
                }, white.opacity(0.55))
            fill(
                shape(167, 209) { p in
                    p.curve(203, 196, 242, 203, 286, 159)
                    p.curve(252, 204, 217, 203, 167, 209)
                }, white.opacity(0.45))
            stroke(shape(62, 192) { $0.curve(61, 166, 72, 141, 79, 136) }, white.opacity(0.75), 3)
            stroke(shape(116, 278) { $0.curve(136, 305, 251, 307, 280, 244) }, ink.light(0.24), 2)
        }
        for _ in 0..<8 {
            let a = between(0.2, 1.5)
            fill(.toolOval(180 + cos(a) * 148, 180 + sin(a) * 148, between(1, 4), between(1, 4)), ink)
        }
    }

    func lid(_ ink: ToolTint) {
        potRing(180, [0xe3e3da, 0xf4f3ee, 0x999995, 0x77756d])
        group {
            ctx.translateBy(x: 180, y: 180)
            for _ in 0..<130 {
                ctx.rotate(by: .pi / 65)
                line(163, 0, 179, 0, black.opacity(0.27), 3.5)
                line(163, 0, 179, 1, white.opacity(0.59), 2.2)
            }
        }
        potRing(171, [0xffffff, 0xf8f8f4, 0xe8e6df, 0xb5b3ab])
        potRing(154, [0x8e8a80, 0xe4e3dd, 0xffffff])
        potRing(150, [0xfaf9f5, 0xe2e1dc])
        potRing(138, [ink.light(0.12), ink, ink.light(-0.13)])
        stroke(.toolOval(180, 180, 129, 129), ink.label.opacity(0.55), 1.5)
        sunStamp(CGPoint(x: 180, y: 180), width: 144, tone: ink.label.opacity(0.89))
    }
}

nonisolated extension ToolDrawing {
    // MARK: - Offset palette knife, 144 × 576

    private func shaft(_ path: CGPath) {
        gloss(
            path,
            [
                0x4f5050, 0xa2a8a7, 0xfafbf9, 0xdddddb, 0xc0c1c1,
                0x848687, 0xe0e1e2, 0x878785, 0x393937,
            ],
            [0, 0.11, 0.24, 0.36, 0.44, 0.73, 0.84, 0.97, 1], across: true)
        stroke(path, black.opacity(0.38), 1.3)
    }

    func knife() {
        let blade = shape(7, 17) { p in
            p.curve(14, 1, 130, 1, 137, 17)
            p.line(127, 124)
            p.curve(125, 157, 83, 189, 83, 216)
            p.line(83, 251)
            p.line(61, 251)
            p.line(61, 216)
            p.curve(61, 189, 19, 157, 17, 124)
            p.closeSubpath()
        }
        gradient(
            blade, [0x7f8384, 0xf6f7f6, 0xdadcde, 0xb9baba, 0xe0e1df, 0x8c9091, 0x5e6163],
            from: .init(x: 0, y: 56), to: .init(x: 115, y: 198))
        group(clip: blade) {
            for _ in 0..<180 {
                let x = between(2, 142)
                let y = between(5, 170)
                line(x, y, x + 1, y + 55, white.opacity(between(0.03, 0.24)), 0.6)
            }
            stroke(blade, white.opacity(0.98), 5)
            stroke(blade, black.opacity(0.6), 2.5)
        }
        shaft(.toolBox(61, 202, 22, 66, 6))
        gloss(
            .toolBox(61, 210, 22, 40, 1),
            [
                black.opacity(0.04), white.opacity(0.65), black.opacity(0.24),
                black.opacity(0.65), white.opacity(0.5), white.opacity(0),
            ])
        let hilt = shape(43, 258) { p in
            p.line(101, 258)
            p.curve(121, 285, 118, 318, 108, 364)
            p.curve(94, 435, 124, 527, 103, 559)
            p.curve(95, 574, 52, 575, 41, 559)
            p.curve(20, 527, 50, 435, 36, 364)
            p.curve(26, 318, 23, 285, 43, 258)
            p.closeSubpath()
        }
        group(clip: hilt) {
            gloss(
                hilt, [0x342115, 0x7a4129, 0xbf7757, 0x9f5a38, 0x763e25, 0x532814, 0x2b1d13],
                [0, 0.13, 0.24, 0.34, 0.54, 0.84, 1], across: true)
            group {
                ctx.translateBy(x: 116, y: 249)
                ctx.rotate(by: .pi / 2)
                grain(span: 345, depth: 87)
            }
            stroke(hilt, 0x422d21, 5)
            line(40, 268, 104, 268, black.opacity(0.24), 10)
            fastener(72, 317, 10, angle: 0.7)
            fastener(72, 515, 10, angle: -0.4)
        }
        shaft(.toolBox(38, 241, 68, 29, 4))
        line(40, 265, 104, 265, black.opacity(0.57), 2)
    }

    func dollop(_ ink: ToolTint) {
        let scoop = shape(10, 34) { p in
            p.curve(3, 21, 16, 12, 35, 14)
            p.curve(70, 16, 108, 1, 129, 20)
            p.curve(152, 34, 126, 63, 130, 85)
            p.curve(109, 94, 106, 120, 67, 106)
            p.curve(50, 99, 36, 85, 22, 95)
            p.curve(19, 84, 25, 61, 10, 34)
        }
        gloss(scoop, [ink.light(0.24), ink.light(0.05), ink, ink.light(-0.1), ink.light(-0.39)])
        stroke(scoop, ink.light(-0.22), 1.5)
        let fold = shape(23, 39) { p in
            p.curve(45, 7, 108, 48, 125, 42)
            p.curve(112, 83, 50, 31, 23, 39)
        }
        gloss(fold, [ink.light(0.52), ink.light(0.08), ink.light(-0.2)])
        stroke(shape(38, 22) { $0.curve(54, 23, 97, 11, 117, 22) }, white.opacity(0.5), 4)
        fill(.toolOval(25, 25, 6, 3), white.opacity(0.8))
        fill(.toolOval(104, 126, 5, 4), ink)
        fill(.toolOval(94, 138, 2, 2), ink)
    }

    // MARK: - Hand sprayer, 180 × 432

    func sprayer() {
        let blue: [ToolTint] = [0x10383b, 0x30767a, 0x4c8d93, 0x215661, 0x102b32]
        let shell: [ToolTint] = [0x7b7e80, 0xd6d8d9, 0xffffff, 0xe9e9e8, 0xc0c1c3, 0x8d9192, 0x515757]
        // Metal insert and a textured hose union at the heel of the grip.
        shaft(.toolBox(63, 367, 54, 64, 6))
        shaft(.toolBox(52, 381, 76, 39, 8))
        for x in stride(from: 58, to: 125, by: 6) {
            line(CGFloat(x), 390, CGFloat(x), 411, black.opacity(0.46), 2.6)
            line(CGFloat(x + 1), 390, CGFloat(x + 1), 411, white.opacity(0.55), 1)
        }
        let trigger = shape(153, 142) { p in
            p.curve(183, 163, 183, 232, 156, 312)
            p.curve(153, 322, 137, 316, 138, 303)
            p.curve(148, 213, 131, 194, 124, 183)
            p.closeSubpath()
        }
        gloss(trigger, blue, across: true)
        stroke(trigger, black.opacity(0.4), 1.5)
        let body = shape(29, 106) { p in
            p.line(151, 106)
            p.curve(165, 181, 123, 204, 127, 256)
            p.curve(128, 298, 152, 378, 132, 378)
            p.line(48, 378)
            p.curve(28, 378, 52, 298, 53, 256)
            p.curve(57, 204, 15, 181, 29, 106)
            p.closeSubpath()
        }
        gloss(body, shell, [0, 0.09, 0.32, 0.67, 0.75, 0.91, 1], across: true)
        stroke(body, black.opacity(0.34), 1.4)
        let grip = shape(72, 193) { p in
            p.curve(74, 218, 74, 302, 60, 352)
            p.curve(60, 375, 120, 375, 120, 352)
            p.curve(106, 302, 106, 218, 108, 193)
            p.curve(100, 180, 80, 180, 72, 193)
        }
        gloss(grip, blue, across: true)
        for y in stride(from: 218, to: 349, by: 10) {
            let dx = 8 + pow((CGFloat(y) - 245) / 31, 2)
            let y = CGFloat(y)
            stroke(
                shape(90 - dx, y) { $0.curve(87, y + 3, 93, y + 3, 90 + dx, y) },
                white.opacity(0.24), 2.5)
        }
        gloss(.toolBox(39, 21, 102, 38, 10), blue, across: true)
        shaft(.toolBox(53, 1, 74, 30, 5))
        let cap = CGPath.toolBox(9, 34, 162, 115, 33)
        gloss(cap, shell, across: true)
        gloss(
            cap, [white.opacity(0.48), white.opacity(0), black.opacity(0.04), black.opacity(0.31)],
            [0, 0.19, 0.77, 1])
        stroke(cap, black.opacity(0.36), 2)
        let dial = CGPath.toolBox(4, 42, 172, 56, 15)
        gloss(dial, blue, across: true)
        stroke(dial, black.opacity(0.63), 2)
        for x in stride(from: 10, through: 170, by: 8) {
            let x = CGFloat(x)
            line(x, 50, x, 88, black.opacity(0.39), 4)
            line(x + 1, 51, x + 1, 88, white.opacity(0.36), 1.7)
        }
        fill(
            shape(80, 126) {
                $0.line(90, 109)
                $0.line(100, 126)
            }, 0x24585c)
    }
}
