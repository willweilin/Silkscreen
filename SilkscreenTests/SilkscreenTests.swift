import Foundation
import Testing

@testable import Silkscreen

@MainActor
struct SilkscreenTests {
    @Test func threeStencilsForEarth() {
        var work = Impression.ready(Film(motif: .orbit, angle: 0.3))
        work.ink = Pigment.all[5]
        for expected: Motif in [.orbit, .ocean, .land] {
            #expect(work.film.motif == expected)
            work.readyToPull()
            work.pull(to: 1, pressure: 0.72)
            #expect(work.press.coverage > 0.99)
            if expected != .land { work.addScreen(true) }
        }
        #expect(work.films.count == 3)
        #expect(work.nextScreen == nil)
        #expect(work.press.layers.map(\.ink) == [0x202020, 0x2645B8, 0x17634B])
    }

    @Test func practiceIsReversible() {
        let studio = Studio()
        studio.work.film = Film(motif: .spark)
        let previous = studio.work
        studio.practice(.pair, own: true)
        studio.work.pull(to: 0.5, pressure: 0.72)
        studio.nextPair()
        #expect(studio.firstPull?.farthest == 0.5)
        #expect(studio.work.press.coverage == 0)
        studio.work.pull(to: 1, pressure: 0.72)
        studio.nextPair()
        #expect(studio.work.stage == .compare)
        studio.restart()
        #expect(studio.work.farthest == 0)
        studio.endPractice()
        #expect(studio.work.id == previous.id)
        #expect(studio.work.film.motif == .spark)
        #expect(studio.work.press.layers.isEmpty)
    }
    @Test func undoRetainsHandwork() {
        let s = Studio()
        s.work = Impression.ready()
        s.work.readyToPull()
        s.begin(.init(x: 0.5, y: 0), force: nil)
        s.drag(.init(x: 0.5, y: 0.37), force: nil)
        s.end(.init(x: 0.5, y: 0.37))
        let partial = s.work.press.coverage
        #expect(partial > 0 && partial < 1)
        s.undo()
        #expect(s.work.press.coverage == 0)
        s.undo(true)
        #expect(s.work.press.coverage == partial)
        s.lift()
        s.lower()
        #expect(s.work.press.coverage == partial)
        #expect(s.work.press.layers.count == 1)
    }
}
