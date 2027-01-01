import CoreGraphics
import Foundation
import Testing
import UIKit

@testable import Silkscreen

@MainActor
struct PixelFilmTests {
    // Inspect coverage in the actual alpha image used for exposure, in top-left film coordinates.
    private func alpha(_ image: CGImage, _ x: CGFloat, _ y: CGFloat) throws -> UInt8 {
        let data = try #require(image.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        let row = Int(y * CGFloat(image.height)) * image.bytesPerRow
        let column = Int(x * CGFloat(image.width)) * 4
        return bytes[row + column + 3]
    }

    @Test func fillStaysInsideTheOutlineAndALeakLeavesEveryPixelUntouched() throws {
        let studio = Studio()
        studio.choose(.blank)
        studio.penWidth = 0.012
        let start = CGPoint(x: 0.20, y: 0.15)
        let inside = CGPoint(x: 0.32, y: 0.25)
        studio.begin(start, force: nil)
        for point in [CGPoint(x: 0.46, y: 0.15), .init(x: 0.46, y: 0.37), .init(x: 0.20, y: 0.37), start] {
            studio.drag(point, force: nil)
        }
        studio.end(start)
        let outline = studio.work.film.mask()
        #expect(try alpha(outline, 0.32, 0.25) == 0)
        #expect(try alpha(outline, 0.20, 0.25) == 255)
        studio.tool = .fill
        studio.begin(inside, force: nil)
        studio.end(inside)
        let filled = studio.work.film.mask()
        #expect(!studio.missedFill)
        #expect(try alpha(filled, 0.32, 0.25) == 255)
        #expect(try alpha(filled, 0.10, 0.25) == 0)
        #expect(try alpha(filled, 0.32, 0.75) == 0)
        studio.undo()
        #expect(CFEqual(studio.work.film.mask().dataProvider?.data, outline.dataProvider?.data))

        studio.tool = .eraser
        let gap = CGPoint(x: 0.20, y: 0.25)
        studio.begin(gap, force: nil)
        studio.end(gap)
        let open = studio.work.film.mask()
        #expect(try alpha(open, 0.20, 0.25) == 0)
        let history = studio.undoStack.count
        studio.tool = .fill
        studio.begin(inside, force: nil)
        studio.end(inside)
        #expect(studio.missedFill)
        #expect(studio.undoStack.count == history)
        #expect(CFEqual(studio.work.film.mask().dataProvider?.data, open.dataProvider?.data))
    }

    @Test func erasedOffCenterPixelsKeepTheirOrientationAndRegistrationAfterReload() throws {
        var film = Film(motif: .blank)
        let dot = CGPoint(x: 0.24, y: 0.19)
        let pen = Mark(points: [dot], width: 0.1, brush: .technical)
        film.raster = try #require(PixelFilm(editing: film, stroke: pen, bucket: nil))
        let eraser = Mark(points: [dot], width: 0.03, brush: .erase)
        film.raster = try #require(PixelFilm(editing: film, stroke: eraser, bucket: nil))
        film.offset = .init(x: 0.10, y: 0.12)
        let data = try PropertyListEncoder().encode(film)
        let restored = try PropertyListDecoder().decode(Film.self, from: data)
        let stored = try #require(restored.raster?.mask())
        #expect(stored.width == 3277 && stored.height == 4096)
        #expect(CFEqual(stored.dataProvider?.data, film.raster?.mask()?.dataProvider?.data))
        let original = restored.mask(1000, placed: false)
        #expect(try alpha(original, 0.24, 0.19) == 0)
        #expect(try alpha(original, 0.27, 0.19) == 255)
        #expect(try alpha(original, 0.27, 0.81) == 0)
        let exposed = restored.mask()
        #expect(try alpha(exposed, 0.37, 0.31) == 255)
        #expect(try alpha(exposed, 0.27, 0.19) == 0)
    }

    @Test func technicalPressureMakesASmallMeasurableChangeToNibWidth() throws {
        let point = CGPoint(x: 0.5, y: 0.5)
        func diameter(_ force: CGFloat?) throws -> Int {
            var dot = Mark(points: [point], width: 0.04, brush: .technical)
            dot.pressure(force)
            let sheet = Film(motif: .blank, marks: [dot]).mask(2000)
            let data = try #require(sheet.dataProvider?.data)
            let bytes = try #require(CFDataGetBytePtr(data))
            let row = sheet.height / 2 * sheet.bytesPerRow
            return (0..<sheet.width).count { bytes[row + 4 * $0 + 3] > 127 }
        }
        let light = try diameter(0.47)
        let ordinary = try diameter(nil)
        let firm = try diameter(1)
        #expect(light < ordinary && ordinary < firm)
        #expect(light >= 52 && firm <= 76)
    }

    @Test func referenceReturnsForAnotherColorAndSurvivesChangingPaper() throws {
        let data = try #require(UIImage(cgImage: Film(motif: .sprig).mask(240)).pngData())
        var reference = try FilmReference(data)
        reference.opacity = 0.32
        reference.placement = FilmViewport().moving(
            from: .init(x: 0.4, y: 0.3), to: .init(x: 0.5, y: 0.45), ratio: 1.9, angle: 0.24, reference: true)
        var work = Impression()
        work.reference = reference
        work.mount()
        work.addScreen(false)
        #expect(work.stage == .draw && work.film.empty)
        #expect(work.reference?.id == reference.id)
        #expect(work.reference?.placement == reference.placement)
        let first = work.id
        work.freshSheet()
        #expect(work.id != first)
        #expect(work.reference?.id == reference.id)
        #expect(work.reference?.opacity == reference.opacity)
        #expect(work.reference?.placement == reference.placement)
    }
}
