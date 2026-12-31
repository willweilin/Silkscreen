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
    var pendingColours: PhotoMap?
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
        reference = nil
        tension = 0.13
        coater = CGPoint(x: 0.5, y: 1)
        stage = .stretch
    }

    mutating func addScreen(_ waves: Bool) {
        pendingColours = nil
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
        pendingColours = nil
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
        if !edition.isEmpty {
            let font = CTFontCreateWithName("Georgia-Italic" as CFString, CGFloat(w) * 0.031, nil)
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(
                    string: edition,
                    attributes: [
                        .font: font, .foregroundColor: CGColor(gray: 0.15, alpha: 0.87),
                    ]))
            ctx.textPosition = CGPoint(x: CGFloat(w) * 0.086, y: CGFloat(h) * 0.058)
            CTLineDraw(line, ctx)
        }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: CGFloat(w), y: -CGFloat(h))
        ctx.setStrokeColor(gray: 0.116, alpha: 0.86)
        for mark in signature { mark.draw(ctx) }
        return ctx.makeImage()!
    }
}

nonisolated struct StoredPrint: Identifiable, Sendable {
    let id: UUID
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
            return StoredPrint(id: id, stage: work.stage, preview: preview, date: date ?? .distantPast)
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
