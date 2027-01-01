import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated enum WallFrame: String, CaseIterable, Codable, Sendable {
    case paper = "No frame"
    case oak = "Oak"
    case black = "Black"
    case white = "White"

    var tone: CGColor {
        switch self {
        case .paper: WallPaint.rgb(0xfcfaf4)
        case .oak: WallPaint.rgb(0xb78654)
        case .black: WallPaint.rgb(0x242321)
        case .white: WallPaint.rgb(0xf0efeb)
        }
    }

    var railColors: [Int] {
        switch self {
        case .oak: [0x906239, 0xe5c398, 0xd5ae7d, 0xc89764, 0x9f7147, 0x694520]
        case .black: [0x171718, 0x474649, 0x303032, 0x272728, 0x373639, 0x101011]
        case .white: [0xaca89e, 0xffffff, 0xf8f7f2, 0xe8e8e5, 0xf9f9f8, 0x888682]
        case .paper: []
        }
    }
}

/// Each impression owns its display choice. The art stays unframed in the print model.
nonisolated struct WallSettings: Codable, Equatable, Sendable {
    var finish = WallFinish()
    var height: CGFloat = 65

    func preview(_ image: CGImage) -> CGImage {
        guard finish.frame != .paper else { return image }
        return finish.render(image, pixels: image.height) ?? image
    }
}

/// Distances are in units of paper height. The print has the same scale on the studio wall,
/// at a real-world anchor, and inside the exported file. No surrounding wall enters a PNG.
nonisolated struct WallFinish: Codable, Equatable, Sendable {
    var frame: WallFrame = .oak
    var mat = true
    var rail: CGFloat { frame == .paper ? 0 : 0.028 }
    var border: CGFloat { mat && frame != .paper ? 0.068 : 0 }
    var width: CGFloat { 0.8 + 2 * (rail + border) }
    var height: CGFloat { 1 + 2 * (rail + border) }
    var depth: CGFloat { frame == .paper ? 0.002 : 0.045 }

    func render(_ image: CGImage, pixels: Int) -> CGImage? {
        let wide = Int((CGFloat(pixels) * width / height).rounded())
        guard
            let ctx = CGContext(
                data: nil, width: wide, height: pixels, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        let rect = CGRect(x: 0, y: 0, width: wide, height: pixels)
        let scale = rect.height / height
        let r = rail * scale
        let edge = border * scale + r
        let printRect = rect.insetBy(dx: edge, dy: edge)
        ctx.translateBy(x: 0, y: rect.height)
        ctx.scaleBy(x: 1, y: -1)
        let paint = WallPaint(ctx: ctx)
        paint.fill(rect, 0xfaf9f5)
        if border > 0 {
            paint.gradient(rect, [0xfdfcf9, 0xf4f2ec], diagonal: true)
            paint.texture(rect, alpha: 0.042)
            let bevel = scale / 380
            ctx.setLineWidth(bevel)
            ctx.setStrokeColor(WallPaint.rgb(0xffffff))
            ctx.stroke(printRect.insetBy(dx: -bevel / 2, dy: -bevel / 2))
            ctx.setStrokeColor(WallPaint.rgb(0xaaa598))
            ctx.strokeLineSegments(between: [
                CGPoint(x: printRect.minX, y: printRect.maxY), CGPoint(x: printRect.minX, y: printRect.minY),
                CGPoint(x: printRect.minX, y: printRect.minY), CGPoint(x: printRect.maxX, y: printRect.minY),
            ])
        }
        ctx.saveGState()
        ctx.translateBy(x: printRect.minX, y: printRect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(origin: .zero, size: printRect.size))
        ctx.restoreGState()

        if r > 0 {
            let aperture = rect.insetBy(dx: r, dy: r)
            paint.recess(aperture, thickness: r * 0.66)
            if border > 0 { paint.recess(printRect, thickness: scale * 0.005) }
            var random = WallGrain(seed: 3513)
            for side in 0..<4 {
                ctx.saveGState()
                ctx.translateBy(x: rect.midX, y: rect.midY)
                ctx.rotate(by: .pi / 2 * CGFloat(side))
                let w = side.isMultiple(of: 2) ? rect.width : rect.height
                let h = side.isMultiple(of: 2) ? rect.height : rect.width
                ctx.translateBy(x: -w / 2, y: -h / 2)
                let railRect = CGRect(x: 0, y: 0, width: w, height: r)
                let railPath = CGMutablePath()
                railPath.addLines(between: [
                    .zero, CGPoint(x: w, y: 0), CGPoint(x: w - r, y: r), CGPoint(x: r, y: r),
                ])
                railPath.closeSubpath()
                ctx.addPath(railPath)
                ctx.clip()
                paint.gradient(railRect, frame.railColors, points: [0, 0.042, 0.095, 0.86, 0.959, 1])
                if frame == .oak { paint.wood(railRect, random: &random, density: w / 820) }
                paint.texture(railRect, alpha: frame == .oak ? 0.092 : 0.036)
                if side == 1 || side == 2 { paint.fill(railRect, 0x241a0c, 0.064) }
                ctx.setStrokeColor(WallPaint.rgb(0x100d09, 0.41))
                ctx.setLineWidth(max(1, scale * 0.0006))
                ctx.strokeLineSegments(between: [.zero, CGPoint(x: r, y: r)])
                ctx.restoreGState()
            }
        }
        return ctx.makeImage()
    }

    func writePNG(_ image: CGImage, to url: URL) throws {
        guard let output = render(image, pixels: 4096),
            let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(file, output, nil)
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
    }
}

nonisolated struct WallGrain {
    var seed: UInt32
    mutating func unit() -> CGFloat {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return CGFloat(seed >> 8) / 16_777_216
    }
}

nonisolated struct WallPaint {
    let ctx: CGContext

    static func rgb(_ value: Int, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255, blue: CGFloat(value & 255) / 255, alpha: alpha)
    }
    func fill(_ rect: CGRect, _ value: Int, _ alpha: CGFloat = 1) {
        ctx.setFillColor(Self.rgb(value, alpha))
        ctx.fill(rect)
    }
    func gradient(
        _ rect: CGRect, _ colors: [Int], points: [CGFloat]? = nil, horizontal: Bool = false,
        diagonal: Bool = false, opacity: [CGFloat]? = nil
    ) {
        let stops = colors.enumerated().map { Self.rgb($0.element, opacity?[$0.offset] ?? 1) }
        guard
            let shading = CGGradient(
                colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                colors: stops as CFArray, locations: points)
        else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(
            shading, start: rect.origin,
            end: CGPoint(
                x: horizontal || diagonal ? rect.maxX : rect.minX,
                y: horizontal ? rect.minY : rect.maxY), options: [])
        ctx.restoreGState()
    }

    private static let grain: CGImage? = {
        let side = 256
        guard
            let tile = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0),
            let address = tile.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        var random = WallGrain(seed: 10)
        for i in 0..<(tile.bytesPerRow * side) { address[i] = UInt8(random.unit() * 255) }
        return tile.makeImage()
    }()

    func texture(_ rect: CGRect, alpha: CGFloat, size: CGFloat = 256) {
        guard let tile = Self.grain else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.setAlpha(alpha)
        ctx.interpolationQuality = .low
        ctx.draw(tile, in: CGRect(x: 0, y: 0, width: size, height: size), byTiling: true)
        ctx.restoreGState()
    }

    func recess(_ rect: CGRect, thickness: CGFloat) {
        let edge = Array(repeating: 0x312413, count: 4)
        let opacity: [CGFloat] = [0.32, 0.11, 0.034, 0]
        let top = CGRect(origin: rect.origin, size: CGSize(width: rect.width, height: thickness))
        let left = CGRect(origin: rect.origin, size: CGSize(width: thickness * 0.78, height: rect.height))
        gradient(top, edge, opacity: opacity)
        gradient(left, edge, horizontal: true, opacity: opacity)
    }

    func wood(_ rect: CGRect, random: inout WallGrain, density: CGFloat) {
        ctx.saveGState()
        ctx.clip(to: rect)
        for _ in 0..<Int(5 * rect.height / density) {
            let x = rect.minX + (random.unit() - 0.35) * rect.width
            let y = rect.minY + random.unit() * rect.height
            let length = (0.07 + random.unit() * 0.73) * rect.width
            let bend = (random.unit() - 0.5) * density * 6
            ctx.setStrokeColor(Self.rgb(random.unit() < 0.42 ? 0xfff6da : 0x4f2d0e, 0.035 + random.unit() * 0.136))
            ctx.setLineWidth((0.14 + random.unit() * 0.74) * density)
            ctx.move(to: CGPoint(x: x, y: y))
            ctx.addQuadCurve(
                to: CGPoint(x: x + length, y: y + bend * 0.6),
                control: CGPoint(x: x + length * 0.55, y: y + bend))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }
}
