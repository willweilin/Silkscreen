import CoreGraphics
import Foundation

// The mask is a single channel, zero for open ink, 255 for closed paper.
// A regular film and a photo separation share the same rendering path.
nonisolated struct PhotoPlate: Codable, Sendable {
    let width, height: Int
    let packed: Data
    var title: String
    init(_ map: PhotoMap, channel: Int, title: String) throws {
        width = map.width
        height = map.height
        self.title = title
        var plane = Data(count: map.classes.count)
        map.classes.withUnsafeBytes { src in
            plane.withUnsafeMutableBytes { dst in
                let input = src.bindMemory(to: UInt8.self)
                let out = dst.bindMemory(to: UInt8.self)
                for i in input.indices { out[i] = input[i] == channel ? 0 : 255 }
            }
        }
        packed = try (plane as NSData).compressed(using: .lzfse) as Data
    }
    func paint(_ c: CGContext) {
        guard (1...4096).contains(width), (1...4096).contains(height),
            let bytes = try? (packed as NSData).decompressed(using: .lzfse) as Data, bytes.count == width * height,
            let provider = CGDataProvider(data: bytes as CFData),
            let mask = CGImage(
                maskWidth: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                provider: provider, decode: nil, shouldInterpolate: true)
        else { return }
        c.saveGState()
        c.translateBy(x: 0, y: 1)
        c.scaleBy(x: 1, y: -1)
        let rect = CGRect(x: 0, y: 0, width: 1, height: 1)
        c.clip(to: rect, mask: mask)
        c.fill(rect)
        c.restoreGState()
    }
}

nonisolated struct PopPalette: Codable, Sendable, Equatable {
    static let colours: [UInt32] = [
        0x0F9997, 0xFFB4C7, 0xFFE03A, 0xED3026, 0x86D9E7, 0x244BC2, 0xFF7A20, 0x9F70DA, 0xB2D640, 0xEE367F,
        0x4E312B, 0x91E8BF,
    ]
    static let presets = [
        PopPalette(inks: [0x079A9A, 0xFFB4C7, 0xFFE03A, 0xED3026, 0x86D9E7]),
        PopPalette(inks: [0x2944B7, 0xFFA0B1, 0xFFDA30, 0xFF5032, 0xB2D640]),
        PopPalette(inks: [0xF980B5, 0x62E1CA, 0xFFBF19, 0xEC242D, 0x4276DC]),
    ]
    var inks: [UInt32]
    var hidden: Set<Int> = []
    static let carbon = Pigment(name: "Photo black", rgb: 0x0B0B12)
    func pigment(_ channel: Int) -> Pigment {
        if channel == 1 { return Self.carbon }
        return Pigment(name: "Ink \(channel-1)", rgb: inks[channel - 2])
    }
}

nonisolated struct PhotoMap: Codable, Sendable {
    let width, height: Int
    let classes: Data
    let channels: [Int]
    var palette: PopPalette

    // Separate by luminance and hue, retaining small changes along engraved
    // edges. Grain is anchored in print space and never flickers on redraw.
    init(_ image: CGImage, threshold: Double, grain: Double, palette: PopPalette, height h: Int, fill: Bool = true)
        throws
    {
        let w = h * 4 / 5
        width = w
        height = h
        self.palette = palette
        let n = w * h
        guard
            let context = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let data = context.data
        else { throw CocoaError(.fileReadCorruptFile) }
        let sx = CGFloat(w) / CGFloat(image.width)
        let sy = CGFloat(h) / CGFloat(image.height)
        let ratio = fill ? max(sx, sy) : min(sx, sy)
        let rw = CGFloat(image.width) * ratio
        let rh = CGFloat(image.height) * ratio
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (CGFloat(w) - rw) / 2, y: (CGFloat(h) - rh) / 2, width: rw, height: rh))
        let pixels = data.assumingMemoryBound(to: UInt8.self)
        var light = [Int](repeating: 0, count: n)
        for i in 0..<n {
            let p = pixels.advanced(by: i * 4)
            light[i] = (Int(p[0]) * 62 + Int(p[1]) * 165 + Int(p[2]) * 29) >> 8
        }
        let cutoff = Int(threshold * 255)
        let spread = Int(255 * grain)
        var labels = Data(count: n)
        var counts = [Int](repeating: 0, count: 7)
        let step = max(1, h / 280)
        labels.withUnsafeMutableBytes { bytes in
            let output = bytes.bindMemory(to: UInt8.self)
            for y in 0..<h {
                for x in 0..<w {
                    let i = y * w + x
                    let p = pixels.advanced(by: i * 4)
                    guard p[3] > 126 else { continue }
                    let r = Int(p[0])
                    let g = Int(p[1])
                    let b = Int(p[2])
                    var v = light[i]
                    if x >= step && y >= step && x < w - step && y < h - step {
                        let sample =
                            (light[i - step] + light[i + step] + light[i - step * w] + light[i + step * w]) / 4
                        v += (v - sample) * 3 / 4
                    }
                    let xx = x * 1700 / h
                    let yy = y * 1700 / h
                    var seed = UInt32(xx) &* 2_654_435_761 &+ UInt32(yy) &* 2_246_822_519
                    seed = (seed ^ (seed >> 16)) &* 3_266_489_917
                    let roughness = (Int((seed >> 16) & 255) + Int(seed & 255) - 255) * spread / 255
                    let k: Int
                    if v + roughness < cutoff {
                        k = 1
                    } else if v > 221 && max(r, g, b) - min(r, g, b) < 50 {
                        k = 0
                    } else if b > r + 10 || g > r + 7 {
                        k = g > b + 42 ? 6 : 2
                    } else if r > b + 39 && g > b + 32 && g * 100 > r * 64 {
                        k = 4
                    } else if r > g + 52 && (g * 100 < r * 34 || g < b + 13) && v < 147 {
                        k = 5
                    } else if max(r, g, b) - min(r, g, b) < 27 {
                        k = v < 140 ? 6 : (v < 186 ? 3 : 4)
                    } else {
                        k = 3
                    }
                    output[i] = UInt8(k)
                    counts[k] += 1
                }
            }
        }
        classes = labels
        channels = (1...6).filter { counts[$0] > n / 8000 }
        withExtendedLifetime(context) {}
    }
    func preview(colour: Bool, palette: PopPalette) -> CGImage? {
        let rgb: [UInt32] = [0xFAF5E8, PopPalette.carbon.rgb] + palette.inks
        let lookup = rgb.enumerated().map { index, ink -> UInt32 in
            let c = index > 1 && (!colour || palette.hidden.contains(index)) ? rgb[0] : ink
            return (c >> 16) | (c & 0x00ff00) | ((c & 255) << 16) | 0xff00_0000
        }
        var rgba = Data(count: width * height * 4)
        classes.withUnsafeBytes { src in
            rgba.withUnsafeMutableBytes { out in
                let p = src.bindMemory(to: UInt8.self)
                let dst = out.bindMemory(to: UInt32.self)
                for i in p.indices { dst[i] = lookup[Int(p[i])] }
            }
        }
        guard let provider = CGDataProvider(data: rgba as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    func stencil(_ channel: Int) throws -> Film {
        let plate = try PhotoPlate(self, channel: channel, title: palette.pigment(channel).name)
        return Film(motif: .blank, plate: plate)
    }
    func printSheet(base: Impression? = nil, colour: Bool) throws -> Impression {
        let black = try stencil(1)
        var item = base ?? Impression.ready(black)
        if base?.stage == .kept {
            // A new colourway never changes an edition already on the rack.
            item.id = UUID()
            item.signature = []
            item.edition = ""
        }
        if base == nil {
            item.ink = PopPalette.carbon
            item.readyToPull()
            item.pull(to: 1, pressure: 0.97)
        }
        if colour {
            for channel in channels where channel > 1 && !palette.hidden.contains(channel) {
                try Task.checkCancellation()
                item.addScreen(false)
                item.film = try stencil(channel)
                item.press.prepare(mask: item.film.mask())
                item.ink = palette.pigment(channel)
                item.readyToPull()
                item.pull(to: 1, pressure: 0.97)
            }
        }
        item.prepared = true
        item.pendingColours = !colour && channels.contains(where: { $0 > 1 }) ? self : nil
        item.stage = .reveal
        item.lifted = 1
        return item
    }
}
