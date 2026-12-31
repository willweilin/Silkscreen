import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import Silkscreen

@MainActor
struct StudioChecks {
    @Test func sparseRinseClearsTheSprayPathAndPreservesMissedAreas() {
        let s = Studio()
        s.work.press.coat(from: .init(x: 0.5, y: 1), to: .init(x: 0.5, y: 0))
        s.work.press.expose(mask: s.work.film.mask())
        s.work.stage = .wash
        let centre = 232 * Press.columns + 240
        let left = 232 * Press.columns + 124
        let right = 232 * Press.columns + 358
        func rinse(_ x: CGFloat) {
            let end = CGPoint(x: x, y: 0.78)
            s.begin(.init(x: x, y: 0.03), force: nil)
            s.drag(end, force: nil)
            s.end(end)
        }
        rinse(0.314)
        #expect(s.work.press.opening[left] == 255)
        #expect(s.work.press.opening[right] == 0)
        #expect(s.work.press.opening[centre] < 255)
        rinse(0.5)
        rinse(0.686)
        #expect(s.work.press.washProgress > 0.999)
        #expect(s.work.press.opening[right] == 255)
        #expect(s.work.press.opening[0] == 0)
    }

    @Test func cancelledStrokeReturnsTheInk() {
        let s = Studio()
        s.work = .ready()
        s.work.readyToPull()
        let full = s.work.press.held
        s.begin(.init(x: 0.5, y: -0.06), force: 0.3)
        s.drag(.init(x: 0.5, y: 0.41), force: 0.74)
        #expect(s.work.press.coverage > 0)
        s.cancelHandwork()
        #expect(!s.touching && s.gestureStage == nil)
        #expect(s.work.press.coverage == 0)
        #expect(s.work.press.held == full)
        s.begin(.init(x: 0.5, y: 0.01), force: nil)
        s.drag(.init(x: 0.5, y: 1), force: nil)
        s.end(.init(x: 0.5, y: 1))
        #expect(s.work.press.coverage == 1)
    }

    @Test func secondInkKeepsTheFirstLayerOnTheSameSheet() {
        var item = Impression.ready()
        item.readyToPull()
        item.pull(to: 1, pressure: 0.72)
        let first = item.press.layers[0]
        let seed = item.press.seed
        item.addScreen(false)
        item.film = Film(motif: .spark)
        item.press.prepare(mask: item.film.mask())
        item.registration = CGPoint(x: 0.036, y: -0.023)
        item.readyToPull()
        item.pull(to: 1, pressure: 0.72)
        #expect(item.press.layers[0].deposit == first.deposit)
        #expect(item.press.layers[1].offset == item.registration)
        #expect(item.press.seed == seed)
        item.freshSheet()
        #expect(item.press.layers.isEmpty)
        #expect(item.film.motif == .spark)
        #expect(item.press.seed != seed)
    }

    @Test func framedOutputAndAllFinishes() throws {
        let sheet = Impression.sample().printImage(height: 800)
        var finish = WallFinish()
        for style in WallFrame.allCases {
            finish.frame = style
            for mat in [true, false] {
                finish.mat = mat
                let proof = try #require(finish.render(sheet, pixels: 800))
                #expect(proof.height == 800)
                #expect(abs(Double(proof.width) / 800 - finish.width / finish.height) < 0.001)
            }
        }
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: file) }
        try WallFinish().writePNG(sheet, to: file)
        let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
        let info = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
        #expect(info[kCGImagePropertyPixelHeight as String] as? Int == 4096)
        #expect(info[kCGImagePropertyPixelWidth as String] as? Int == 3409)
    }

    @Test func twoPullsPracticeDoesNotReplaceAnUnfinishedDrawing() {
        let studio = Studio()
        let mark = Mark(points: [.init(x: 0.21, y: 0.24), .init(x: 0.18, y: 0.16)], width: 0.04)
        studio.work.film.marks.append(mark)
        studio.guided = false
        studio.checkpoint()
        studio.work.film.marks.append(mark)
        let id = studio.work.id
        studio.practice(.pair, own: true)
        let start = studio.work.press.opening
        studio.work.pull(to: 0.44, pressure: 0.8)
        studio.nextPair()
        #expect(studio.work.press.opening == start)
        #expect(studio.firstPull?.press.seed == studio.work.press.seed)
        studio.endPractice()
        #expect(studio.work.id == id && !studio.guided)
        #expect(studio.work.film.marks.count == 2)
        studio.undo()
        #expect(studio.work.film.marks.count == 1)
    }
}
