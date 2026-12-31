import CoreGraphics
import Foundation

/// The physical screen is independent of display points. Each cell stores a fraction
/// in 0...255. The film itself can be rasterised again at paper resolution.
nonisolated struct Press: Codable, Sendable {
    static let columns = 480
    static let rows = 600
    static let cells = columns * rows

    /// Copy-on-write byte maps keep undo snapshots cheap. Reject malformed saves
    /// before allowing the renderer to read cells through a buffer pointer.
    struct Field: Codable, Equatable, Sendable {
        private var bytes: Data

        init(_ value: UInt8 = 0) { bytes = Data(repeating: value, count: Press.cells) }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let stored = try container.decode(Data.self)
            if stored.count == Press.cells {
                bytes = stored
            } else {
                bytes = try (stored as NSData).decompressed(using: .lzfse) as Data
            }
            guard bytes.count == Press.cells else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "Incorrect screen dimensions")
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            let packed = try (bytes as NSData).compressed(using: .lzfse) as Data
            try container.encode(packed.count < bytes.count ? packed : bytes)
        }

        subscript(_ i: Int) -> UInt8 { bytes[i] }

        @inline(__always)
        func read<T>(_ body: (UnsafeBufferPointer<UInt8>) -> T) -> T {
            bytes.withUnsafeBytes { body($0.bindMemory(to: UInt8.self)) }
        }

        @inline(__always)
        mutating func edit(_ body: (UnsafeMutableBufferPointer<UInt8>) -> Void) {
            bytes.withUnsafeMutableBytes { body($0.bindMemory(to: UInt8.self)) }
        }

        init(mask: CGImage) {
            bytes = Press.alpha(mask, width: Press.columns, height: Press.rows)
        }
    }

    struct Layer: Codable, Sendable {
        let ink: UInt32
        let offset: CGPoint
        let coated: Field
        let film: Field
        let opening: Field
        let soft: Field
        var deposit = Field()
    }

    private(set) var layers: [Layer] = []
    private(set) var seed = UInt32.random(in: .min ... .max)
    private(set) var coated = Field()
    private(set) var exposed = false
    private(set) var film = Field()
    private(set) var soft = Field()
    private(set) var opening = Field(255)
    private(set) var held = Field()
    private(set) var surface = Field()
    private(set) var bead: CGFloat = 0
    private var coatedCount = 0
    private var originalSoft = 0
    private var remainingSoft = 0
    private var openArea = cells * 255
    private var printedArea = 0
    private var layerActive = false

    var coating: CGFloat { CGFloat(coatedCount) / CGFloat(Self.cells) }
    var washProgress: CGFloat {
        originalSoft > 0 ? 1 - CGFloat(remainingSoft) / CGFloat(originalSoft) : 1
    }
    var coverage: CGFloat {
        openArea > 0 ? CGFloat(printedArea) / CGFloat(openArea) : 0
    }

    static func alpha(_ image: CGImage, width: Int, height: Int) -> Data {
        var alpha = Data(count: width * height)
        alpha.withUnsafeMutableBytes { p in
            guard
                let c = CGContext(
                    data: p.baseAddress, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return }
            c.interpolationQuality = .high
            c.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return alpha
    }

    // Sample the crossed row centres once each, even if successive touch events
    // are closer together than one cell or a fast stroke skips a whole screen.
    private static func row(_ y: CGFloat) -> Int {
        Int((max(0, min(1, y)) * CGFloat(rows)).rounded())
    }

    mutating func coat(from: CGPoint, to: CGPoint, width: CGFloat = 1.04) {
        guard !exposed, to.y < from.y, width > 0 else { return }
        let w = Self.columns
        let h = Self.rows
        let start = Self.row(to.y)
        let stop = Self.row(from.y)
        guard start < stop else { return }
        var added = 0
        coated.edit { coat in
            opening.edit { aperture in
                for y in start..<stop {
                    let t = ((CGFloat(y) + 0.5) / CGFloat(h) - from.y) / (to.y - from.y)
                    let x = from.x + t * (to.x - from.x)
                    let lo = Int((max(0, min(1, x - width / 2)) * CGFloat(w)).rounded())
                    let hi = Int((max(0, min(1, x + width / 2)) * CGFloat(w)).rounded())
                    for i in (y * w + lo)..<(y * w + hi) where coat[i] == 0 {
                        coat[i] = 255
                        aperture[i] = 0
                        added += 1
                    }
                }
            }
        }
        coatedCount += added
        openArea -= added * 255
    }

    /// The opaque drawing protects only the emulsion actually present on the
    /// mesh. Protected cells are still blocked until their binder is rinsed out.
    mutating func expose(mask: CGImage) {
        guard !exposed else { return }
        film = Field(mask: mask)
        var total = 0
        film.read { alpha in
            coated.read { coat in
                soft.edit { residue in
                    for i in 0..<Self.cells where coat[i] != 0 {
                        residue[i] = alpha[i]
                        total += Int(alpha[i])
                    }
                }
            }
        }
        originalSoft = total
        remainingSoft = total
        exposed = true
    }

    /// Integrate a circular spray along a segment, feathering its edge. Repeated
    /// passes and slow movement accumulate dose, while the hardened part survives.
    mutating func wash(from: CGPoint, to: CGPoint, strength: CGFloat = 1) {
        guard exposed, remainingSoft > 0, !layerActive, strength > 0 else { return }
        let w = Self.columns
        let h = Self.rows
        let radius = Float(w) * 0.222
        let ax = Float(from.x) * Float(w)
        let ay = Float(from.y) * Float(h)
        let bx = Float(to.x) * Float(w)
        let by = Float(to.y) * Float(h)
        let dx = bx - ax
        let dy = by - ay
        let inverse = 1 / max(0.00001, dx * dx + dy * dy)
        let x0 = max(0, Int(min(ax, bx) - radius))
        let x1 = min(w, Int(max(ax, bx) + radius) + 1)
        let y0 = max(0, Int(min(ay, by) - radius))
        let y1 = min(h, Int(max(ay, by) + radius) + 1)
        guard x0 < x1, y0 < y1 else { return }
        let dose = Float(strength) * 255
        let radialScale = 1 / (radius * radius)
        var removed = 0
        var freed = 0

        film.read { alpha in
            soft.edit { residue in
                opening.edit { aperture in
                    for y in y0..<y1 {
                        let v = Float(y) + 0.5 - ay
                        for x in x0..<x1 {
                            let i = y * w + x
                            guard residue[i] > 0 else { continue }
                            let u = Float(x) + 0.5 - ax
                            let t = max(0, min(1, (u * dx + v * dy) * inverse))
                            let sx = u - t * dx
                            let sy = v - t * dy
                            let falloff = 1 - (sx * sx + sy * sy) * radialScale
                            guard falloff > 0 else { continue }
                            let take = min(Int(residue[i]), Int(dose * min(1, 2.25 * falloff) + 0.5))
                            residue[i] -= UInt8(take)
                            removed += take
                            // Binder holds a cell closed until the last quarter dissolves.
                            let opened = max(0, Int(alpha[i]) - 4 * Int(residue[i]))
                            freed += opened - Int(aperture[i])
                            aperture[i] = UInt8(opened)
                        }
                    }
                }
            }
        }
        remainingSoft -= removed
        openArea += freed
    }

    /// A prepared screen has undergone a complete coat, exposure and rinse.
    mutating func prepare(mask: CGImage) {
        newScreen()
        coat(from: CGPoint(x: 0.5, y: 1), to: CGPoint(x: 0.5, y: 0))
        expose(mask: mask)
        opening = film
        soft = Field()
        remainingSoft = 0
        openArea = originalSoft
    }

    mutating func load(amount: CGFloat = 1) {
        bead = min(1, max(0, bead + amount))
    }

    /// Fill apertures from a finite bead, subtracting both the skim on the
    /// emulsion and the ink trapped inside open cells. Paper is never involved.
    mutating func flood(from: CGFloat, to: CGFloat) {
        let start = Self.row(from)
        let end = Self.row(to)
        guard start > end, bead > 0 else { return }
        let w = Self.columns
        let normalizer = 1 / (CGFloat(Self.cells) * 255)
        var free = bead
        opening.read { aperture in
            held.edit { stock in
                surface.edit { skim in
                    for y in (end..<start).reversed() {
                        guard free > 0 else { break }
                        let amount = UInt8(min(255, free * CGFloat(Self.rows) * 255))
                        var filled = 0
                        var spread = 0
                        for i in (y * w)..<((y + 1) * w) {
                            if aperture[i] != 0, stock[i] < amount {
                                filled += Int(amount - stock[i]) * Int(aperture[i])
                                stock[i] = amount
                            }
                            if skim[i] < amount {
                                spread += Int(amount - skim[i])
                                skim[i] = amount
                            }
                        }
                        free -= normalizer * (0.29 * CGFloat(spread) + 0.64 * CGFloat(filled) / 255)
                    }
                }
            }
        }
        bead = max(0, free)
    }

    mutating func beginLayer(ink: UInt32, offset: CGPoint = .zero) {
        guard !layerActive else { return }
        layers.append(Layer(ink: ink, offset: offset, coated: coated, film: film, opening: opening, soft: soft))
        layerActive = true
        printedArea = 0
    }

    /// Pressure controls how much of the trapped column leaves the mesh.
    /// Repeating a pass can transfer the residual ink, never more than was loaded.
    mutating func pull(from: CGFloat, to: CGFloat, pressure: CGFloat = 0.7) {
        let start = Self.row(from)
        let end = Self.row(to)
        guard layerActive, !layers.isEmpty, start < end else { return }
        let transfer = Int((0.31 + 0.66 * max(0, min(1, pressure))) * 255)
        let range = (start * Self.columns)..<(end * Self.columns)
        var swept = 0
        var scraped = 0
        opening.read { aperture in
            held.edit { stock in
                surface.edit { skim in
                    layers[layers.count - 1].deposit.edit { sheet in
                        for i in range {
                            scraped += Int(skim[i]) - Int(skim[i]) / 5
                            skim[i] /= 5
                            guard stock[i] > 0, aperture[i] > 0 else { continue }
                            let delivery = min(255 - Int(sheet[i]), (Int(stock[i]) * transfer + 127) / 255)
                            guard delivery > 0 else { continue }
                            if sheet[i] == 0 { swept += Int(aperture[i]) }
                            sheet[i] += UInt8(delivery)
                            stock[i] -= UInt8(delivery)
                        }
                    }
                }
            }
        }
        printedArea += swept
        // The blade gathers most of the top film into its rolling front.
        bead = min(1, bead + 0.29 * CGFloat(scraped) / CGFloat(Self.cells * 255))
    }

    mutating func newScreen() {
        let saved = layers
        let paperSeed = seed
        self = Press()
        layers = saved
        seed = paperSeed
    }

    /// Rescue any earlier stencil, including missed washes and uncoated strips.
    mutating func reuseScreen(at index: Int) {
        guard layers.indices.contains(index) else { return }
        let saved = layers[index]
        newSheet()
        coated = saved.coated
        film = saved.film
        opening = saved.opening
        soft = saved.soft
        exposed = true
        coatedCount = coated.read { $0.reduce(0) { $0 + Int($1) } / 255 }
        openArea = opening.read { $0.reduce(0) { $0 + Int($1) } }
        remainingSoft = soft.read { $0.reduce(0) { $0 + Int($1) } }
        originalSoft = film.read { alpha in
            coated.read { layer in
                var amount = 0
                for i in 0..<Self.cells where layer[i] > 0 { amount += Int(alpha[i]) }
                return amount
            }
        }
    }

    mutating func newSheet() {
        layers.removeAll()
        layerActive = false
        printedArea = 0
        seed &+= 0x9e37_79b9
        held = Field()
        surface = Field()
        bead = 0
    }
}
