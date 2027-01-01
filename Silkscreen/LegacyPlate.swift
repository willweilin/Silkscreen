// Decodes single-channel plates in preexisting saved prints.
import CoreGraphics
import Foundation

// The mask is a single channel, zero for open ink, 255 for closed paper.
// A regular film and a photo separation share the same rendering path.
nonisolated struct PhotoPlate: Codable, Sendable {
    let width, height: Int
    let packed: Data
    var title: String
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
