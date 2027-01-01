import CoreGraphics
import Foundation
import Metal
import Testing

@testable import Silkscreen

struct MaterialMotionTests {
    @Test func offsetCoaterLeavesItsMissedCrestAtLastContact() throws {
        var press = Press()
        press.coat(from: .init(x: 0.50, y: 1), to: .init(x: 0.63, y: 0.86))
        let edge = press.emulsionFront
        #expect(edge[6] > 0.93 && edge[6] < 1)
        #expect(edge[6] > edge[35])
        press.coat(from: .init(x: 0.63, y: 0.86), to: .init(x: 0.63, y: 0.15))
        let ridge = press.emulsionFront
        #expect(ridge[6] == edge[6] && ridge[35] == edge[35])
        #expect(abs(ridge[230] - 0.15) < 0.002)
        let file = try PropertyListEncoder().encode(press)
        var restored = try PropertyListDecoder().decode(Press.self, from: file)
        #expect(restored.emulsionFront == ridge)
        restored.coat(from: .init(x: 0.5, y: 1), to: .init(x: 0.5, y: 0))
        #expect(restored.emulsionFront.allSatisfy { $0 == 0 })
    }

    @Test func aGapSurvivesFloodPullSaveAndSecondPass() throws {
        var press = Press()
        press.prepare(mask: Film().mask())
        let row = 232 * Press.columns
        let left = row + 160
        let middle = row + 240
        let right = row + 320
        #expect(!press.hasPlacedInk)
        press.placeInk(from: 0.20, to: 0.41)
        press.placeInk(from: 0.80, to: 0.59)
        #expect(press.hasPlacedInk)
        #expect(press.inkProfile[240] == 0)
        press.flood(from: 1, to: 0.55)
        #expect(press.held[left] == 0)
        let file = try PropertyListEncoder().encode(press)
        var loaded = try PropertyListDecoder().decode(Press.self, from: file)
        loaded.flood(from: 0.55, to: 0)
        #expect(loaded.held[left] == 255 && loaded.held[right] == 255)
        #expect(loaded.surface[middle] == 0 && loaded.held[middle] == 0)
        loaded.beginLayer(ink: 0xE43D30)
        loaded.pull(from: 0, to: 0.5)
        loaded.pull(from: 0.5, to: 1)
        loaded.pull(from: 0, to: 1)
        let sheet = try #require(loaded.layers.first)
        #expect(sheet.deposit[left] > 0 && sheet.deposit[right] > 0)
        #expect(sheet.deposit[middle] == 0)
        #expect(loaded.inkProfile[240] == 0)
        #expect(loaded.coverage > 0 && loaded.coverage < 1)
        let result = PrintRenderer.paper(loaded, masks: [Film().mask(600)], height: 600)
        let pixels = try #require(result.dataProvider?.data) as Data
        func green(_ cell: Int) -> Int {
            var total = 0
            for x in (cell - 5)...(cell + 5) { total += Int(pixels[x * 4 + 1]) }
            return total / 11
        }
        #expect(green(left) < 150 && green(right) < 150)
        #expect(green(middle) > 210)
        loaded.newSheet()
        #expect(!loaded.hasPlacedInk)
        #expect(loaded.inkProfile.allSatisfy { $0 == 0 })
    }

    @Test func dabsAndFastDragsAreIndependentOfSampleCount() {
        var press = Press()
        press.placeInk(from: -0.6, to: -0.32)
        #expect(!press.hasPlacedInk)
        press.placeInk(from: 0.20, to: 0.20)
        #expect(press.inkProfile[96] > 0.9)
        #expect(press.inkProfile[120] == 0)
        var quick = press
        quick.placeInk(from: 0.9, to: 0.35)
        quick.flood(from: 1, to: 0)
        press.placeInk(from: 0.35, to: 0.48)
        press.placeInk(from: 0.48, to: 0.70)
        press.placeInk(from: 0.70, to: 0.90)
        for i in (1...80).reversed() {
            press.flood(from: CGFloat(i) / 80, to: CGFloat(i - 1) / 80)
        }
        #expect(quick.inkProfile == press.inkProfile)
        #expect(quick.held == press.held)
        #expect(quick.surface == press.surface)
    }

    @Test func olderUniformBeadsRemainUsable() throws {
        var work = Press()
        work.load(amount: 0.75)
        let encoded = try JSONEncoder().encode(work)
        let object = try JSONSerialization.jsonObject(with: encoded)
        var original = try #require(object as? [String: Any])
        original.removeValue(forKey: "reservoirs")
        let file = try JSONSerialization.data(withJSONObject: original)
        var resumed = try JSONDecoder().decode(Press.self, from: file)
        #expect(resumed.hasPlacedInk)
        resumed.flood(from: 1, to: 0)
        work.flood(from: 1, to: 0)
        #expect(work.held == resumed.held)
        #expect(work.inkProfile == resumed.inkProfile)
    }

    @Test func scraperSpeedsChangeBothPitchAndGain() {
        typealias MetalLip = StudioSound.Scrape
        let slow = MetalLip.drive(0.10)
        let medium = MetalLip.drive(0.75)
        let fast = MetalLip.drive(3.5)
        #expect(MetalLip.drive(0) == 0)
        #expect(MetalLip.pitch(slow) < MetalLip.pitch(medium))
        #expect(MetalLip.pitch(fast) > 1.4 * MetalLip.pitch(medium))
        #expect(MetalLip.gain(slow) < MetalLip.gain(medium))
        #expect(MetalLip.gain(fast) > 1.5 * MetalLip.gain(medium))
    }

    // Exercise the actual solver offscreen. The valve closes after five frames.
    // Measure the water's centre of mass before it travels off the bottom rail.
    @MainActor @Test func waterFallsAndDrainsAfterRelease() throws {
        let resources = try #require(WetSurface.Resources.shared)
        let width = 120
        let height = 150
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: width, height: height, mipmapped: false)
        descriptor.storageMode = .shared
        descriptor.usage = [.shaderRead, .shaderWrite]
        var a = try #require(resources.device.makeTexture(descriptor: descriptor))
        var b = try #require(resources.device.makeTexture(descriptor: descriptor))
        descriptor.pixelFormat = .r8Unorm
        let mass = try #require(resources.device.makeTexture(descriptor: descriptor))
        let region = MTLRegionMake2D(0, 0, width, height)
        [UInt8](repeating: 0, count: width * height).withUnsafeBytes {
            mass.replace(region: region, mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: width)
        }

        func advance(_ frames: Range<Int>) throws -> (total: Float, centre: Float) {
            let command = try #require(resources.queue.makeCommandBuffer())
            for frame in frames {
                let pass = try #require(command.makeComputeCommandEncoder())
                var input = WetSurface.Input()
                input.contact = .init(0.5, 0.26, 1, 1)
                input.motion = .init(Float(frame) / 60, 1, frame < 5 ? 1 : 0, 0.62)
                input.history = .init(0.5, 0.26, frame == 0 ? 1 : 0, 0.37)
                pass.setComputePipelineState(resources.solve)
                pass.setTexture(a, index: 0)
                pass.setTexture(b, index: 1)
                pass.setTexture(mass, index: 2)
                pass.setBytes(&input, length: MemoryLayout<WetSurface.Input>.stride, index: 0)
                [Float](repeating: 0, count: width).withUnsafeBytes {
                    pass.setBytes($0.baseAddress!, length: $0.count, index: 1)
                }
                pass.dispatchThreads(
                    .init(width: width, height: height, depth: 1),
                    threadsPerThreadgroup: .init(width: 8, height: 8, depth: 1))
                pass.endEncoding()
                swap(&a, &b)
            }
            command.commit()
            command.waitUntilCompleted()
            try #require(command.status == .completed)
            var pixels = [Float16](repeating: 0, count: width * height * 4)
            pixels.withUnsafeMutableBytes {
                a.getBytes($0.baseAddress!, bytesPerRow: width * 8, from: region, mipmapLevel: 0)
            }
            var total: Float = 0
            var moment: Float = 0
            for i in 0..<(width * height) {
                let depth = Float(pixels[i * 4])
                total += depth
                moment += Float(i / width) * depth
            }
            return (total, moment / max(total, 0.001) / Float(height))
        }

        let impact = try advance(0..<5)
        let falling = try advance(5..<13)
        let drained = try advance(13..<60)
        #expect(impact.total > 1)
        #expect(falling.centre > impact.centre + 0.06)
        #expect(drained.total < impact.total * 0.02)
    }
}

@MainActor
struct ToolTravelTests {
    private func stroke(_ studio: Studio, _ from: CGFloat, _ to: CGFloat) {
        let end = CGPoint(x: 0.5, y: to)
        studio.begin(.init(x: 0.5, y: from), force: nil)
        studio.drag(end, force: nil)
        studio.end(end)
    }

    @Test func regrippingNearBottomDoesNotCompleteAPartialPull() {
        let studio = Studio()
        defer { studio.sound.stop() }
        studio.work = .ready()
        studio.work.readyToPull()
        stroke(studio, 0, 0.37)
        studio.lift()
        studio.lower()
        stroke(studio, 0.98, 0.99)
        #expect(abs(studio.work.blade - 0.38) < 0.0001)
        #expect(studio.work.press.coverage > 0 && studio.work.press.coverage < 1)
        stroke(studio, 0.30, 0.90)
        #expect(studio.work.blade == 1)
        #expect(studio.work.press.coverage == 1)
        #expect(studio.work.press.layers.count == 1)
    }

    @Test func regrippingNearTopDoesNotCompleteACoatOrFlood() {
        let studio = Studio()
        defer { studio.sound.stop() }
        studio.work.stage = .coat
        stroke(studio, 1, 0.72)
        stroke(studio, 0.025, 0.015)
        #expect(abs(studio.work.coater.y - 0.71) < 0.0001)
        #expect(abs(studio.work.press.coating - 0.29) < 0.002)
        stroke(studio, 0.756, 0.06)
        #expect(studio.work.press.coating == 1)

        studio.work = .ready()
        studio.work.press.load()
        studio.work.stage = .flood
        stroke(studio, 0.98, 0.66)
        stroke(studio, 0.02, 0.01)
        #expect(studio.stage == .flood)
        #expect(abs(studio.work.blade - 0.67) < 0.0001)
        #expect(studio.work.press.held[232 * Press.columns + 240] == 0)
        stroke(studio, 0.71, 0.059)
        #expect(studio.stage == .paper)
        #expect(studio.work.press.held[232 * Press.columns + 240] == 255)
    }

    @Test func displacedGuideAndKnifeUseLocalScreenCoordinates() throws {
        let studio = Studio()
        defer { studio.sound.stop() }
        for offset: CGFloat in [-0.067, 0.067] {
            studio.work = .ready()
            studio.work.stage = .bead
            studio.work.registration = CGPoint(x: offset, y: offset)
            for x: CGFloat in [0.35, 0.65] {
                let point = CGPoint(x: x + offset, y: 0.935 + offset)
                studio.begin(point, force: nil)
                let knife = try #require(studio.knife)
                #expect(abs(knife.x - x) < 0.0001 && abs(knife.y - 0.935) < 0.0001)
                studio.end(point)
                #expect(studio.stage == .bead)
                let column = Int(x * CGFloat(Press.columns))
                #expect(studio.work.press.inkProfile[column] > 0.9)
            }
            stroke(studio, 1.03 + offset, 0.04 + offset)
            #expect(studio.stage == .paper)
            studio.insertSheet()
            stroke(studio, -0.01 + offset, 0.99 + offset)
            let layer = try #require(studio.work.press.layers.first)
            let row = 232 * Press.columns
            #expect(layer.offset == studio.work.registration)
            #expect(layer.deposit[row + 168] > 0 && layer.deposit[row + 312] > 0)
            #expect(layer.deposit[row + 240] == 0)
        }
    }

    @Test func accessibleFloodKeepsExistingGaps() {
        let studio = Studio()
        defer { studio.sound.stop() }
        studio.work = .ready()
        studio.work.stage = .bead
        studio.work.press.placeInk(from: 0.19, to: 0.39)
        studio.activateSurface()
        #expect(studio.stage == .flood)
        studio.activateSurface()
        let row = 232 * Press.columns
        #expect(studio.work.press.held[row + 160] == 255)
        #expect(studio.work.press.held[row + 240] == 0)
    }
}
