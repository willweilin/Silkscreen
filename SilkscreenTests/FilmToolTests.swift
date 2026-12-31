import CoreGraphics
import Foundation
import Testing
import UIKit

@testable import Silkscreen

@MainActor
struct FilmToolTests {
    func alpha(_ image: CGImage, _ x: CGFloat, _ y: CGFloat) -> UInt8 {
        let bytes = image.dataProvider!.data!
        let offset = Int(y * CGFloat(image.height)) * image.bytesPerRow + 4 * Int(x * CGFloat(image.width))
        return CFDataGetBytePtr(bytes)![offset + 3]
    }

    @Test func pinchKeepsAnchorAndClampsTravel() {
        let start = CGPoint(x: 0.31, y: 0.68)
        let moved = CGPoint(x: 0.42, y: 0.56)
        let enlarged = FilmViewport().moving(from: start, to: moved, ratio: 3.6)
        #expect(abs(enlarged.filmPoint(moved).x - start.x) < 0.00001)
        #expect(abs(enlarged.filmPoint(moved).y - start.y) < 0.00001)
        let pan = enlarged.moving(from: moved, to: start, ratio: 1)
        #expect(abs(pan.filmPoint(start).x - start.x) < 0.00001)
        let limit = pan.moving(from: start, to: .init(x: 11, y: -11), ratio: 6)
        #expect(limit.scale == 8 && limit.pan == CGPoint(x: 3.5, y: -3.5))
        #expect(limit.moving(from: moved, to: start, ratio: 0.1) == FilmViewport())
    }

    @Test func eraserCutsDesignAndNewInkCanFillIt() throws {
        let s = Studio()
        s.tool = .eraser
        let centre = CGPoint(x: 0.5, y: 0.39)
        s.begin(.init(x: 0.5, y: 0.22), force: nil)
        s.drag(.init(x: 0.5, y: 0.49), force: nil)
        s.end(.init(x: 0.5, y: 0.49))
        let cut = try #require(s.mask)
        #expect(alpha(cut, 0.50, 0.39) == 0)
        #expect(alpha(cut, 0.55, 0.39) == 255)
        #expect(s.hasInk)
        s.undo()
        #expect(alpha(try #require(s.mask), 0.5, 0.39) == 255)
        s.begin(centre, force: nil)
        s.cancelHandwork()
        #expect(s.redoStack.count == 1 && s.draft == nil)
        s.undo(true)
        s.tool = .pen
        s.begin(centre, force: nil)
        s.end(centre)
        let detail = s.work.film.mask(4096)
        #expect(alpha(detail, 0.50, 0.39) == 255)
        #expect(alpha(detail, 0.5, 0.35) == 0)
        #expect(alpha(detail, 0.6, 0.35) == 255)
    }

    @Test func erasingTheLastDotDisablesMount() {
        let studio = Studio()
        studio.choose(.blank)
        let point = CGPoint(x: 0.54, y: 0.34)
        studio.begin(point, force: nil)
        studio.end(point)
        #expect(studio.hasInk)
        studio.tool = .eraser
        studio.begin(point, force: nil)
        studio.end(point)
        #expect(!studio.hasInk)
        studio.undo()
        #expect(studio.hasInk)
    }

    @Test func penIsRoundAndFollowsSmoothedMidpoints() throws {
        var mark = Mark(points: [.init(x: 0.4, y: 0.5)], width: 0.04, brush: .technical)
        let dot = Film(motif: .blank, marks: [mark]).mask(1000)
        #expect(alpha(dot, 0.418, 0.5) == 255)
        #expect(alpha(dot, 0.4, 0.514) == 255)
        #expect(alpha(dot, 0.4, 0.518) == 0)
        mark.sample(.init(x: 0.402, y: 0.501), zoom: 1)
        #expect(try #require(mark.points.last).x < 0.402)
        mark.sample(.init(x: 0.5, y: 0.53), zoom: 1)
        var curves = 0
        mark.path.applyWithBlock { if $0.pointee.type == .addQuadCurveToPoint { curves += 1 } }
        #expect(curves == 1)
        let legacy = try JSONDecoder().decode(
            Mark.self, from: Data(#"{"points":[[0.2,0.3]],"width":0.02,"ellipse":false}"#.utf8))
        #expect(legacy.brush == nil)
    }

    @Test func referenceSurvivesDraftButCannotExposeOrPrint() throws {
        let studio = Studio()
        let data = try #require(UIImage(cgImage: Film(motif: .sprig).mask(400)).pngData())
        var reference = try FilmReference(data)
        reference.opacity = 0.27
        studio.choose(.blank)
        studio.setReference(reference)
        let stored = try PropertyListEncoder().encode(studio.work)
        let loaded = try PropertyListDecoder().decode(Impression.self, from: stored)
        #expect(loaded.reference?.opacity == 0.27)
        #expect(loaded.reference?.image?.height == 400)
        #expect(!studio.hasInk)
        studio.work.mount()
        #expect(studio.work.reference == nil)
        var example = Impression.sample()
        let clean = example.printImage(height: 600)
        example.reference = reference
        let traced = example.printImage(height: 600)
        #expect(CFEqual(clean.dataProvider?.data, traced.dataProvider?.data))
    }
}

@MainActor
struct StudioDepthTests {
    @Test func shadersCompile() throws {
        _ = try WetSurface.Resources()
    }
    @Test func referenceAndSheetStayTogether() throws {
        let studio = Studio()
        studio.choose(.blank)
        studio.editReference()
        let data = try #require(UIImage(cgImage: Film().mask(600)).pngData())
        studio.work.reference = try FilmReference(data)
        let anchor = CGPoint(x: 0.37, y: 0.31)
        let shifted = CGPoint(x: 0.6, y: 0.4)
        let placement = FilmViewport().moving(from: anchor, to: shifted, ratio: 2.3, angle: 0.46, reference: true)
        studio.work.reference?.placement = placement
        studio.finishReference()
        #expect(!studio.editingReference)
        let screen = FilmViewport().moving(
            from: anchor, to: shifted, ratio: 6.2, angle: 0.58, space: .init(width: 1.8, height: 1.2),
            detail: false)
        let p = screen.screenPoint(shifted)
        let film = screen.filmPoint(.init(x: p.x + 0.5, y: p.y + 0.5))
        let photo = placement.filmPoint(film)
        #expect(abs(photo.x - anchor.x) < 0.00001 && abs(photo.y - anchor.y) < 0.00001)
        for x: CGFloat in [0, 1] {
            for y: CGFloat in [0, 1] {
                let corner = screen.screenPoint(.init(x: x, y: y))
                #expect(abs(corner.x) <= 0.90001 && abs(corner.y) <= 0.60001)
            }
        }
        studio.editReference()
        studio.finishReference(remove: true)
        #expect(studio.work.reference == nil)
        studio.undo()
        #expect(studio.work.reference?.placement == placement)
    }
}
