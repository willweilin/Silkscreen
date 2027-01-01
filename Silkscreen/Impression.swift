import CoreText
import ImageIO
import UIKit
import UniformTypeIdentifiers

nonisolated enum Station: String, Codable, Sendable, CaseIterable {
    case draw = "Film"
    case stretch = "Stretch"
    case coat = "Coat"
    case position = "Exposure bed"
    case closed = "Expose"
    case peel = "Remove film"
    case wash = "Washout"
    case load = "Ink"
    case bead = "Load"
    case flood = "Flood"
    case paper = "Paper"
    case lower = "Lower"
    case pull = "Pull"
    case reveal = "Impression"
    case register = "Registration"
    case rack = "Drying rack"
    case kept = "Print"
    case compare = "Two pulls"

    var onBed: Bool { [.position, .closed, .peel].contains(self) }
    var onRack: Bool { self == .rack || self == .kept }
    var hasSheet: Bool { [.lower, .pull, .reveal, .register, .rack, .kept].contains(self) }
    var isInk: Bool { [.load, .bead, .flood].contains(self) }
}

nonisolated struct Impression: Codable, Sendable, Identifiable {
    var id = UUID()
    var guidance: Bool?
    var reference: FilmReference?
    var wall: WallSettings?
    var stage: Station = .draw
    var film = Film()
    var press = Press()
    var ink: Pigment = .red
    var films: [Film] = []
    var signature: [Mark] = []
    var edition = ""
    var tension: CGFloat = 0.13
    var coater = CGPoint(x: 0.5, y: 1)
    var blade: CGFloat = 1
    var farthest: CGFloat = 0
    var lifted: CGFloat = 0
    var registration = CGPoint.zero
    var potOpen = false
    var prepared = false
    // Travel and ink coverage differ when the knife left a dry lane.
    var canFinishPull: Bool { blade < 0.999 && press.coverage < 0.985 }
    var skippedInk: Bool { farthest >= 0.999 && press.coverage < 0.985 }
    var guidedWaves: Bool { film.motif == .sun && films.count == 1 }
    var nextScreen: Motif? {
        if film.motif == .orbit { return .ocean }
        if film.motif == .ocean { return .land }
        return guidedWaves ? .waves : nil
    }
    var isReady: Bool {
        prepared
            || [.load, .bead, .flood, .paper, .lower, .pull, .reveal, .rack, .kept, .register, .compare].contains(
                stage)
    }

    mutating func mount() {
        tension = 0.13
        coater = CGPoint(x: 0.5, y: 1)
        stage = .stretch
    }

    mutating func addScreen(_ waves: Bool) {
        press.newScreen()
        let newMotif = waves ? nextScreen ?? .waves : .blank
        film = Film(motif: newMotif, offset: waves ? film.offset : .zero)
        registration = .zero
        ink = newMotif == .land ? Pigment.all[3] : .blue
        farthest = 0
        blade = 1
        lifted = 0
        potOpen = false
        prepared = waves
        stage = waves ? .register : .draw
        if waves { press.prepare(mask: film.mask()) }
    }

    mutating func freshSheet() {
        id = UUID()
        press.newSheet()
        signature = []
        edition = ""
        films = []
        blade = 1
        farthest = 0
        registration = .zero
        potOpen = false
        lifted = 0
        stage = .load
    }

    mutating func lower() {
        // A second lowering during a partial impression must reuse the existing ink layer.
        if stage == .lower {
            press.beginLayer(ink: ink.rgb, offset: registration)
            films.append(film)
            farthest = 0
            blade = 0
        }
        lifted = 0
        stage = .pull
    }

    mutating func pull(to y: CGFloat, pressure: CGFloat) {
        let to = min(1, max(0, y))
        guard stage == .pull, to > blade else { return }
        press.pull(from: blade, to: to, pressure: pressure)
        blade = to
        farthest = max(to, farthest)
    }

    static func ready(_ film: Film = Film()) -> Self {
        var work = Self()
        work.film = film
        work.press.prepare(mask: film.mask())
        work.prepared = true
        work.tension = 1
        work.stage = .load
        return work
    }

    mutating func readyToPull() {
        press.load()
        press.flood(from: 1, to: 0)
        stage = .lower
        lower()
    }

    static func sample() -> Self {
        var sample = ready()
        sample.readyToPull()
        sample.pull(to: 1, pressure: 0.8)
        sample.addScreen(true)
        sample.readyToPull()
        sample.pull(to: 1, pressure: 0.8)
        sample.stage = .kept
        return sample
    }

    func printImage(height: Int, wet: Bool = false, signed: Bool = true) -> CGImage {
        // Release each high-resolution mask before requesting the next ink separation.
        let paper = PrintRenderer.paper(press, height: height, wet: wet) { index in
            films.indices.contains(index) ? films[index].mask(height) : nil
        }
        guard signed, !signature.isEmpty || !edition.isEmpty else { return paper }
        let w = paper.width
        let h = paper.height
        let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.draw(paper, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: CGFloat(w), y: -CGFloat(h))
        PrintMargin.draw(edition: edition, signature: signature, in: ctx)
        return ctx.makeImage()!
    }
}

/// Rack, thumbnails and 4K exports use the same top-left, unit paper coordinates.
nonisolated enum PrintMargin {
    static let title = CGRect(x: 0.086, y: 0.897, width: 0.405, height: 0.07)
    static let signingArea = CGRect(x: 0.535, y: 0.868, width: 0.405, height: 0.11)

    static func penPoint(_ point: CGPoint) -> CGPoint {
        let area = signingArea.insetBy(dx: 0.006, dy: 0.005)
        return CGPoint(x: min(area.maxX, max(area.minX, point.x)), y: min(area.maxY, max(area.minY, point.y)))
    }

    static func draw(edition: String, signature: [Mark], in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        let name = edition.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { drawTitle(name, in: ctx) }
        guard !signature.isEmpty else { return }

        // Older sheets allowed strokes across the whole margin and beyond the page.
        // Fit those strokes as one drawing, preserving their relative spacing and aspect.
        var bounds = CGRect.null
        for stroke in signature {
            let radius = stroke.width * max(0.5, (stroke.radii?.max() ?? 1) * 0.65)
            for point in stroke.points {
                bounds = bounds.union(
                    CGRect(
                        x: point.x - radius, y: point.y - radius,
                        width: 2 * radius, height: 2 * radius))
            }
        }
        if !bounds.isNull && !signingArea.contains(bounds) {
            let scale = min(1, signingArea.width / bounds.width, signingArea.height / bounds.height)
            ctx.translateBy(x: signingArea.midX, y: signingArea.midY)
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -bounds.midX, y: -bounds.midY)
        }
        ctx.setStrokeColor(gray: 0.116, alpha: 0.86)
        ctx.setFillColor(gray: 0.116, alpha: 0.86)
        for mark in signature { mark.draw(ctx) }
    }

    private static func drawTitle(_ name: String, in ctx: CGContext) {
        // Measure in a fixed design space, including italic overhangs and fallback fonts.
        // Scale the entire line uniformly so wide titles stay complete on every sheet.
        let font = CTFontCreateWithName("Georgia-Italic" as CFString, 31, nil)
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(
                string: name,
                attributes: [
                    .font: font, .foregroundColor: CGColor(gray: 0.15, alpha: 0.87),
                ]))
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let advance = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
        let bounds = CGRect(x: 0, y: -descent, width: advance, height: ascent + descent)
            .union(CTLineGetBoundsWithOptions(line, .useGlyphPathBounds))
        guard bounds.width > 0, bounds.height > 0 else { return }
        let fit = min(1, title.width * 1000 / bounds.width, title.height * 1250 / bounds.height)
        ctx.saveGState()
        ctx.translateBy(x: title.minX, y: title.midY)
        ctx.scaleBy(x: fit / 1000, y: -fit / 1250)
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: -bounds.minX, y: -bounds.midY)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}

nonisolated struct StoredPrint: Identifiable, Sendable {
    let id: UUID
    let name: String
    let stage: Station
    let preview: CGImage
    let date: Date
}

nonisolated enum Archive {
    static var folder: URL {
        let root = URL.applicationSupportDirectory
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
                return root.appending(path: "Test Prints").appending(
                    path: UserDefaults.standard.string(forKey: "testFolder") ?? "Session",
                    directoryHint: .isDirectory)
            }
        #endif
        return root.appending(path: "Studio", directoryHint: .isDirectory)
    }

    static func save(_ work: Impression) throws {
        let dir = folder
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(work)
        try data.write(to: dir.appending(path: work.id.uuidString + ".silk"), options: .atomic)
    }

    static func read(_ id: UUID) throws -> Impression {
        let file = folder.appending(path: id.uuidString + ".silk")
        return try PropertyListDecoder().decode(Impression.self, from: Data(contentsOf: file))
    }

    static func entries() -> [StoredPrint] {
        let files =
            (try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.compactMap { file -> StoredPrint? in
            guard file.pathExtension == "silk",
                let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent),
                let work = try? read(id)
            else { return nil }
            let preview: CGImage
            if !work.films.isEmpty {
                preview = work.printImage(height: 420)
            } else if [.draw, .stretch, .coat, .position, .closed].contains(work.stage) {
                preview = work.film.mask(420)
            } else {
                preview = PrintRenderer.mesh(work.press, ink: work.ink.rgb)
            }
            let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            let thumbnail = work.stage == .kept ? work.wall?.preview(preview) ?? preview : preview
            return StoredPrint(
                id: id, name: work.edition, stage: work.stage, preview: thumbnail, date: date ?? .distantPast)
        }.sorted { $0.date > $1.date }
    }

    static func writePNG(_ image: CGImage, id: UUID) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(
            path: id.uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appending(path: "Silkscreen.png")
        guard let dest = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
        return file
    }
}
