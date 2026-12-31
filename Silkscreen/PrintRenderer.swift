import CoreGraphics
import Foundation

/// Both preview and export sample the same sheet. All colour math uses straight
/// sRGB swatches; screen output is premultiplied, paper output is opaque.
nonisolated enum PrintRenderer {
    private static func image(_ data: Data, width: Int, height: Int) -> CGImage {
        let provider = CGDataProvider(data: data as CFData)!
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: info, provider: provider, decode: nil,
            shouldInterpolate: true, intent: .defaultIntent)!
    }

    @inline(__always)
    private static func pack(_ r: Int, _ g: Int, _ b: Int, _ a: Int = 255) -> UInt32 {
        UInt32(truncatingIfNeeded: r | (g << 8) | (b << 16) | (a << 24))
    }

    static func mesh(_ press: Press, ink: UInt32, light: Bool = false) -> CGImage {
        let w = Press.columns
        let h = Press.rows
        let r = Int(ink >> 16 & 255)
        let g = Int(ink >> 8 & 255)
        let b = Int(ink & 255)
        var data = Data(count: w * h * 4)
        data.withUnsafeMutableBytes { raw in
            let output = raw.bindMemory(to: UInt32.self)
            press.opening.read { aperture in
                press.soft.read { soft in
                    press.held.read { held in
                        press.surface.read { skim in
                            for i in 0..<Press.cells {
                                let hole = Int(aperture[i])
                                let paste = Int(soft[i])
                                let trail = Int(skim[i]) * (154 + ((i * 13 + i / 9) & 15)) / 255
                                let pigment = max(trail, Int(held[i]) * hole / 255)
                                let body = (255 - hole) * (light ? 255 : 244) / 255
                                let a = body * (255 - pigment) / 255
                                let x = i % w
                                let y = i / w
                                // Ridges run with the metal coater. Darken the
                                // cured part against light to show the openings.
                                let line = (x &* 739 + (x / 9) &* 13) & 7
                                let shade = line + 7 - (x + y) / 72 - (light ? 40 : 0)
                                let cr = max(0, 13 + shade + paste * 117 / 255)
                                let cg = 135 + shade + paste * 74 / 255
                                let cb = 132 + shade + paste * 58 / 255
                                output[i] = pack(
                                    (cr * a + pigment * r) / 255,
                                    (cg * a + pigment * g) / 255,
                                    (cb * a + pigment * b) / 255,
                                    a + pigment)
                            }
                        }
                    }
                }
            }
        }
        return image(data, width: w, height: h)
    }

    /// Fibres and paper relief are specified in 4K sheet coordinates. Two
    /// differently scaled samplings and a per-sheet origin keep the profile
    /// stable through pull, lift, relaunch, and export.
    private struct Pulp {
        var height: Int16
        var light: Int16

        static func mill() -> [Pulp] {
            var state: UInt32 = 0xa41a_0c0d
            func random() -> Float {
                state = state &* 1_664_525 &+ 1_013_904_223
                return Float(state >> 8) / 16_777_216
            }
            let side = 512
            var heights = [Float](repeating: 0, count: side * side)
            @inline(__always) func index(_ x: Int, _ y: Int) -> Int {
                (x & 511) + ((y & 511) << 9)
            }
            // Fine felt grain, then bowed fibres flattened into the sheet.
            for i in heights.indices {
                heights[i] = 21 * (random() + random() + random() - 1.5)
            }
            for _ in 0..<22000 {
                var x = random() * 512
                var y = random() * 512
                let angle = random() * (2 * .pi)
                var dx = cos(angle)
                var dy = sin(angle)
                let turn = (random() - 0.5) * 0.036
                let length = 5 + Int(random() * 28)
                let depth = (random() - 0.49) * 74
                for j in 0..<length {
                    let ix = Int(floor(x))
                    let iy = Int(floor(y))
                    let u = x - Float(ix)
                    let v = y - Float(iy)
                    let value = depth * min(1, Float(min(j, length - j)) * 0.27)
                    heights[index(ix, iy)] += value * (1 - u) * (1 - v)
                    heights[index(ix + 1, iy)] += value * u * (1 - v)
                    heights[index(ix, iy + 1)] += value * (1 - u) * v
                    heights[index(ix + 1, iy + 1)] += value * u * v
                    x += dx
                    y += dy
                    dx -= turn * dy
                    dy += turn * dx
                }
            }
            return heights.indices.map { i in
                let x = i % side
                let y = i / side
                let tl = heights[index(x - 1, y - 1)]
                let br = heights[index(x + 1, y + 1)]
                let relief = heights[i]
                return Pulp(height: Int16(relief), light: Int16((br - tl) * 0.129 + relief * 0.064))
            }
        }
    }

    private static let pulp = Pulp.mill()

    private struct Sheet {
        let paper: Data
        let tooth: Data

        init(seed: UInt32, width: Int, height: Int) {
            let x0 = Int(seed & 511)
            let y0 = Int((seed >> 9) & 511)
            let x1 = Int((seed >> 18) & 511)
            let y1 = Int((seed >> 23) & 511)
            var paper = Data(count: width * height * 4)
            var tooth = Data(count: width * height)
            let xs = (0..<width).map { (2 * $0 + 1) * 3277 / (2 * width) }
            let filtered = height < 1700
            paper.withUnsafeMutableBytes { p in
                let color = p.bindMemory(to: UInt32.self)
                tooth.withUnsafeMutableBytes { t in
                    let contact = t.bindMemory(to: UInt8.self)
                    pulp.withUnsafeBufferPointer { fibers in
                        for y in 0..<height {
                            let v = (2 * y + 1) * 4096 / (2 * height)
                            let row = (y0 + v) & 511
                            for x in 0..<width {
                                let u = xs[x]
                                let fine = fibers[(row << 9) | ((x0 + u) & 511)]
                                let a = (x1 + ((3 * u + v) >> 4)) & 511
                                let b = (y1 + ((3 * v - u) >> 4)) & 511
                                let coarse = fibers[(b << 9) | a]
                                let relief = Int(fine.height) + Int(coarse.height)
                                let shade = Int(fine.light) + Int(coarse.light) * 2 / 3
                                let brightness = min(7, max(-18, filtered ? shade * 2 / 3 : shade))
                                let i = y * width + x
                                color[i] = pack(248 + brightness, 245 + brightness, 236 + brightness)
                                contact[i] = UInt8(clamping: 128 + relief)
                            }
                        }
                    }
                }
            }
            self.paper = paper
            self.tooth = tooth
        }
    }

    /// Thumbnail stock has a limited cache; a full resolution export never stays
    /// in it. NSCache serialises insertions and responds to memory pressure.
    private final class Stock: @unchecked Sendable {
        final class Box {
            let sheet: Sheet
            init(_ sheet: Sheet) { self.sheet = sheet }
        }
        let cache = NSCache<NSString, Box>()
        init() { cache.totalCostLimit = 20_000_000 }

        func sheet(seed: UInt32, width: Int, height: Int) -> Sheet {
            guard height <= 1600 else { return Sheet(seed: seed, width: width, height: height) }
            let key = "\(seed)-\(height)" as NSString
            if let stock = cache.object(forKey: key) { return stock.sheet }
            let sheet = Sheet(seed: seed, width: width, height: height)
            cache.setObject(Box(sheet), forKey: key, cost: width * height * 5)
            return sheet
        }
    }

    private static let stock = Stock()

    static func paper(
        _ press: Press, masks: [CGImage] = [], height: Int = 800,
        wet: Bool = false, maskAt: ((Int) -> CGImage?)? = nil
    ) -> CGImage {
        let h = max(1, min(4096, height))
        let w = Int((Double(h) * 0.8).rounded())
        let sheet = stock.sheet(seed: press.seed, width: w, height: h)
        var data = sheet.paper
        for (n, layer) in press.layers.enumerated() {
            let mask = autoreleasepool {
                (n < masks.count ? masks[n] : maskAt?(n)).map { Press.alpha($0, width: w, height: h) } ?? Data()
            }
            apply(
                layer, mask: mask, width: w, height: h,
                wet: wet && n == press.layers.count - 1, tooth: sheet.tooth, to: &data)
        }
        return image(data, width: w, height: h)
    }

    private static func apply(
        _ layer: Press.Layer, mask: Data, width: Int, height: Int,
        wet: Bool, tooth: Data, to data: inout Data
    ) {
        let ox = Int((layer.offset.x * CGFloat(width)).rounded())
        let oy = Int((layer.offset.y * CGFloat(height)).rounded())
        guard abs(ox) < width, abs(oy) < height else { return }
        let r = Float(layer.ink >> 16 & 255)
        let g = Float(layer.ink >> 8 & 255)
        let b = Float(layer.ink & 255)
        let pigment = SIMD3<Float>(r, g, b)
        let useFilm = !mask.isEmpty
        let reach = max(1, height / 1800)
        let x0 = max(0, -ox)
        let x1 = min(width, width - ox)
        let y0 = max(0, -oy)
        let y1 = min(height, height - oy)
        let xs = (0..<width).map { (2 * $0 + 1) * Press.columns / (2 * width) }

        data.withUnsafeMutableBytes { raw in
            let output = raw.bindMemory(to: UInt32.self)
            tooth.withUnsafeBytes { t in
                let contact = t.bindMemory(to: UInt8.self)
                mask.withUnsafeBytes { alpha in
                    let source = alpha.bindMemory(to: UInt8.self)
                    layer.opening.read { holes in
                        layer.deposit.read { paint in
                            layer.coated.read { coated in
                                layer.film.read { film in
                                    for y in y0..<y1 {
                                        let row = (2 * y + 1) * Press.rows / (2 * height) * Press.columns
                                        let dest = (y + oy) * width + ox
                                        for x in x0..<x1 {
                                            let i = row + xs[x]
                                            guard paint[i] > 0 else { continue }
                                            let j = dest + x
                                            let depth = Int(paint[i])
                                            let surface = Int(contact[j])
                                            var area = Int(holes[i])

                                            var edge = 0
                                            if useFilm && coated[i] > 0 {
                                                let q = y * width + x
                                                let art = Int(source[q])
                                                var contactArea = art
                                                if film[i] < 255, x >= reach, x < width - reach,
                                                    y >= reach, y < height - reach
                                                {
                                                    // Where softened fibres meet the edge of a
                                                    // deposit they wick a small amount sideways.
                                                    let u = Int(source[q - reach]) + Int(source[q + reach])
                                                    let v =
                                                        Int(source[q - width * reach])
                                                        + Int(source[q + width * reach])
                                                    let neighbour = (u + v) / 4
                                                    edge = abs(art - neighbour)
                                                    let wick = (128 - surface) * edge / (height < 1700 ? 140 : 54)
                                                    contactArea = min(
                                                        255, max(0, (art * 3 + neighbour) / 4 + wick))
                                                }
                                                if contactArea == 0 { continue }
                                                area = contactArea * area / max(1, Int(film[i]))
                                            }

                                            // A thick transfer buries the paper tooth. A light
                                            // one skips its hollows and leaves fibres visible.
                                            let relief = max(0, surface - depth - 8)
                                            let contactFraction = max(0, 1 - Float(relief) / 56)
                                            let thin = 1 - Float(depth) / 255
                                            let opacity = (1 - thin * thin * 0.7) * contactFraction
                                            let amount = min(1, Float(area) / 255 * opacity)
                                            let pixel = output[j]
                                            let before = SIMD3(
                                                Float(pixel & 255), Float((pixel >> 8) & 255),
                                                Float((pixel >> 16) & 255))
                                            // A translucent dry overprint absorbs some of the
                                            // lower colour. A wet pull has a directional glint.
                                            let reflected = before / SIMD3<Float>(248, 245, 236)
                                            let underprint = pigment * (0.34 + reflected * 0.66)
                                            let grain = Float(128 - surface) * 0.117 - Float(edge) * 0.091
                                            let shine = wet ? max(0, grain - 1) * 2.1 : 0
                                            let after = before + amount * (underprint + grain + shine - before)
                                            output[j] = pack(
                                                Int(max(0, min(255, after.x))),
                                                Int(max(0, min(255, after.y))),
                                                Int(max(0, min(255, after.z))))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
