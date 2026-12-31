import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import Silkscreen

struct ImpressionTests {
    // Average across a small patch, so a pinhole in the paper isn't mistaken
    // for a missing mark. Samples use the same top-left origin as the artist.
    private func sample(_ image: CGImage, _ x: CGFloat, _ y: CGFloat, channel: Int = 1) -> Int {
        let px = Int(x * CGFloat(image.width))
        let py = Int(y * CGFloat(image.height))
        let data = image.dataProvider!.data!
        return withExtendedLifetime(data) {
            let source = CFDataGetBytePtr(data)!
            var sum = 0
            for v in (py - 4)...(py + 4) {
                for u in (px - 4)...(px + 4) {
                    sum += Int(source[v * image.bytesPerRow + 4 * u + channel])
                }
            }
            return sum / 81
        }
    }

    @Test func crookedRayMakesItThroughToAnExport() throws {
        var work = Impression()
        let ray = Mark(
            points: [
                .init(x: 0.16, y: 0.14), .init(x: 0.20, y: 0.19), .init(x: 0.26, y: 0.21),
            ], width: 0.022)
        work.film = Film(motif: .blank, marks: [ray], offset: CGPoint(x: 0.13, y: 0.10))
        work.press.coat(from: .init(x: 0.5, y: 1), to: .init(x: 0.5, y: 0))
        work.press.expose(mask: work.film.mask())
        work.press.wash(from: .init(x: 0.28, y: 0.24), to: .init(x: 0.40, y: 0.31))
        #expect(work.press.washProgress == 1)
        work.registration = CGPoint(x: 0.075, y: -0.052)
        work.readyToPull()
        work.pull(to: 1, pressure: 0.78)

        let proof = work.printImage(height: 4096)
        #expect(proof.width == 3277 && proof.height == 4096)
        #expect(sample(proof, 0.405, 0.238) < 140)
        #expect(sample(proof, 0.20, 0.19) > 190)
        #expect(sample(proof, 0.33, 0.29) > 190)
        #expect(sample(proof, 0.405, 0.762) > 190)
        let id = UUID()
        let url = try Archive.writePNG(proof, id: id)
        defer {
            let folder = url.deletingLastPathComponent()
            if folder.lastPathComponent == id.uuidString { try? FileManager.default.removeItem(at: folder) }
        }
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
        #expect(properties[kCGImagePropertyPixelHeight as String] as? Int == 4096)
        #expect(properties[kCGImagePropertyPixelWidth as String] as? Int == 3277)
    }

    @Test func liftSaveResumeAndFinishTheSamePull() throws {
        var work = Impression.ready()
        work.readyToPull()
        var fast = work
        fast.pull(to: 1, pressure: 0.74)
        work.pull(to: 0.38, pressure: 0.74)
        let half = work.printImage(height: 640)
        #expect(work.press.coverage > 0.4 && work.press.coverage < 0.6)
        #expect(sample(half, 0.5, 0.29) < 150)
        #expect(sample(half, 0.5, 0.47) > 200)

        for _ in 0..<3 {
            work.lifted = 1
            work.stage = .reveal
            work.pull(to: 1, pressure: 0.74)
            #expect(work.blade == 0.38)
            work.lower()
            #expect(work.press.layers.count == 1 && work.films.count == 1)
        }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let bytes = try encoder.encode(work)
        var restored = try PropertyListDecoder().decode(Impression.self, from: bytes)
        #expect(restored.id == work.id)
        #expect(restored.press.seed == work.press.seed)
        #expect(restored.printImage(height: 640).dataProvider?.data == half.dataProvider?.data)
        restored.pull(to: 1, pressure: 0.74)
        #expect(restored.press.coverage == 1)
        #expect(restored.press.held == fast.press.held)
        #expect(restored.press.layers[0].deposit == fast.press.layers[0].deposit)
    }

    @Test func reuseAnImperfectFirstScreenAfterPrintingWaves() {
        var work = Impression()
        work.press.coat(from: .init(x: 0.46, y: 1), to: .init(x: 0.46, y: 0), width: 0.92)
        work.press.expose(mask: work.film.mask())
        work.press.wash(from: .init(x: 0.32, y: 0.34), to: .init(x: 0.48, y: 0.37))
        let stencil = work.press
        work.readyToPull()
        work.pull(to: 1, pressure: 0.77)
        work.addScreen(true)
        work.readyToPull()
        work.pull(to: 1, pressure: 0.77)
        #expect(work.press.layers.count == 2)
        let firstFilm = work.films[0]
        work.press.reuseScreen(at: 0)
        work.film = firstFilm
        work.freshSheet()
        #expect(work.press.layers.isEmpty && work.films.isEmpty)
        #expect(work.press.opening == stencil.opening)
        #expect(work.press.soft == stencil.soft)
        #expect(work.press.washProgress == stencil.washProgress)
        #expect(work.press.coating == stencil.coating)
        #expect(work.press.seed != stencil.seed)
        work.readyToPull()
        work.pull(to: 1, pressure: 0.77)
        let reprint = work.printImage(height: 720)
        #expect(sample(reprint, 0.40, 0.36) < 150)
        #expect(sample(reprint, 0.96, 0.36) < 150)
        #expect(sample(reprint, 0.74, 0.36) > 180)
    }

    @Test func overprintAndSignatureUseTheRightSheet() {
        var work = Impression.ready()
        work.readyToPull()
        work.pull(to: 1, pressure: 0.8)
        work.addScreen(false)
        work.film = Film()
        work.press.prepare(mask: work.film.mask())
        work.registration = .init(x: 0.1, y: 0)
        work.readyToPull()
        work.pull(to: 1, pressure: 0.8)
        work.signature = [Mark(points: [.init(x: 0.73, y: 0.93), .init(x: 0.90, y: 0.93)], width: 0.02)]
        let signed = work.printImage(height: 800)
        let unsigned = work.printImage(height: 800, signed: false)
        #expect(sample(signed, 0.50, 0.38, channel: 2) < sample(signed, 0.85, 0.38, channel: 2))
        #expect(sample(signed, 0.50, 0.38, channel: 0) < sample(signed, 0.25, 0.38, channel: 0))
        #expect(sample(signed, 0.80, 0.93) < 130)
        #expect(sample(unsigned, 0.80, 0.93) > 200)
    }
}
