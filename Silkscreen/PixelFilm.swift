import CoreGraphics
import Foundation

/// The editable film is a plate at paper resolution. Only a gesture in flight
/// has sample points. Undo retains compressed 8-bit coverage, never a replay.
nonisolated struct PixelFilm: Codable, Sendable {
    static let width = 3277
    static let height = 4096
    static let stride = 3328
    private let bytes: Data
    let empty: Bool

    init?(editing film: Film, stroke: Mark?, bucket: CGPoint?) {
        let n = Self.stride * Self.height
        var pixels: Data
        if let raster = film.raster {
            guard let source = raster.unpacked else { return nil }
            pixels = source
        } else {
            pixels = Data(repeating: 255, count: n)
        }
        let changed: Bool = pixels.withUnsafeMutableBytes { storage in
            guard let pointer = storage.baseAddress,
                let context = CGContext(
                    data: pointer, width: Self.width, height: Self.height,
                    bitsPerComponent: 8, bytesPerRow: Self.stride,
                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { return false }
            if film.raster == nil && !film.empty {
                // Flatten a starter design or a draft from an earlier app version once.
                let rect = CGRect(x: 0, y: 0, width: Self.width, height: Self.height)
                context.saveGState()
                context.clip(to: rect, mask: film.mask(Self.height, placed: false))
                context.setFillColor(gray: 0, alpha: 1)
                context.fill(rect)
                context.restoreGState()
            }
            if let bucket {
                return Self.fill(storage.bindMemory(to: UInt8.self), at: bucket)
            }
            guard let stroke else { return false }
            context.translateBy(x: 0, y: CGFloat(Self.height))
            context.scaleBy(x: CGFloat(Self.width), y: -CGFloat(Self.height))
            let gray: CGFloat = stroke.brush == .erase ? 1 : 0
            context.setFillColor(gray: gray, alpha: 1)
            context.setStrokeColor(gray: gray, alpha: 1)
            stroke.draw(context, preview: true)
            return true
        }
        guard changed, let packed = try? (pixels as NSData).compressed(using: .lz4) else { return nil }
        bytes = packed as Data
        empty =
            stroke?.brush == .erase
            && pixels.withUnsafeBytes { data in
                let v = data.bindMemory(to: UInt64.self)
                for i in v.indices where v[i] != UInt64.max { return false }
                return true
            }
    }

    // A scanline fill visits connected clear pixels only. Reject a leaky outline
    // as soon as any span reaches an edge and discard the scratch buffer.
    private static func fill(_ p: UnsafeMutableBufferPointer<UInt8>, at point: CGPoint) -> Bool {
        let x = Int(point.x * CGFloat(width))
        let y = Int(point.y * CGFloat(height))
        guard (0..<width).contains(x), (0..<height).contains(y), p[y * stride + x] >= 128 else { return false }
        var seeds = [y * stride + x]
        while let seed = seeds.popLast() {
            if p[seed] < 128 { continue }
            let row = seed / stride
            guard row > 0, row < height - 1 else { return false }
            let start = row * stride
            let end = start + width - 1
            var left = seed
            var right = seed
            while left > start && p[left - 1] >= 128 { left -= 1 }
            while right < end && p[right + 1] >= 128 { right += 1 }
            guard left > start, right < end else { return false }
            var upper = false
            var lower = false
            for i in left...right {
                p[i] = 0
                let a = p[i - stride] >= 128
                let b = p[i + stride] >= 128
                if a && !upper { seeds.append(i - stride) }
                if b && !lower { seeds.append(i + stride) }
                upper = a
                lower = b
            }
        }
        return true
    }

    private var unpacked: Data? {
        guard let data = try? (bytes as NSData).decompressed(using: .lz4) as Data,
            data.count == Self.stride * Self.height
        else { return nil }
        return data
    }

    func mask() -> CGImage? {
        guard !empty, let data = unpacked, let src = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            maskWidth: Self.width, height: Self.height, bitsPerComponent: 8, bitsPerPixel: 8,
            bytesPerRow: Self.stride, provider: src, decode: nil, shouldInterpolate: true)
    }
    static func draw(_ mask: CGImage, in context: CGContext) {
        context.saveGState()
        context.translateBy(x: 0, y: 1)
        context.scaleBy(x: 1, y: -1)
        let rect = CGRect(x: 0, y: 0, width: 1, height: 1)
        context.clip(to: rect, mask: mask)
        context.fill(rect)
        context.restoreGState()
    }
}
