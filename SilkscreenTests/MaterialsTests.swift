import CoreGraphics
import Foundation
import Testing

@testable import Silkscreen

struct MaterialsTests {
    private let red: UInt32 = 0xe43d30

    // Quartz writes y up. Our film, screen, and paper use y down.
    private func circle(
        _ x: CGFloat = 0.5, _ y: CGFloat = 0.5,
        radius: CGFloat = 0.28, alpha: CGFloat = 1
    ) -> CGImage {
        let c = CGContext(
            data: nil, width: 800, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(red: 0, green: 0, blue: 0, alpha: alpha)
        c.fillEllipse(
            in: CGRect(
                x: (x - radius) * 800, y: (1 - y) * 1000 - radius * 800,
                width: 1600 * radius, height: 1600 * radius))
        return c.makeImage()!
    }

    private func ready() -> Press {
        var press = Press()
        press.prepare(mask: circle())
        press.load()
        press.flood(from: 1, to: 0)
        press.beginLayer(ink: red)
        return press
    }

    @Test func interruptedPullAndLift() {
        var press = ready()
        press.pull(from: 0, to: 0.5)
        #expect(abs(press.coverage - 0.5) < 0.005)
        let half = press
        let firstLook = PrintRenderer.paper(half, height: 300)
        let secondLook = PrintRenderer.paper(half, height: 300)
        #expect(firstLook.dataProvider?.data == secondLook.dataProvider?.data)
        press.pull(from: 0.5, to: 0.5)
        #expect(press.layers.last?.deposit == half.layers.last?.deposit)
        press.pull(from: 0.5, to: 1)
        #expect(press.coverage == 1)
        #expect(half.coverage < 0.51)
        var fast = ready()
        fast.pull(from: 0, to: 1)
        #expect(fast.layers.last?.deposit == press.layers.last?.deposit)
        var slow = ready()
        for step in 0..<723 {
            slow.pull(from: CGFloat(step) / 723, to: CGFloat(step + 1) / 723)
        }
        #expect(slow.layers.last?.deposit == fast.layers.last?.deposit)
    }

    @Test func floodAndRepeat() {
        var press = ready()
        #expect(press.coverage == 0)
        #expect(press.bead > 0 && press.bead < 1)
        let original = press.opening
        let oldSeed = press.seed
        press.pull(from: 0, to: 1)
        let once = press.layers.last!.deposit
        let remainder = press.held
        press.pull(from: 0, to: 1)
        #expect(press.layers.last!.deposit != once)
        #expect(press.held != remainder)
        press.newSheet()
        #expect(press.seed != oldSeed)
        #expect(press.opening == original)
        #expect(press.bead == 0)
        #expect(press.layers.isEmpty)
        press.beginLayer(ink: red)
        press.pull(from: 0, to: 1)
        #expect(press.coverage == 0)
    }

    @Test func bareStripAndSoftCoating() {
        var press = Press()
        press.coat(from: CGPoint(x: 0.45, y: 1), to: CGPoint(x: 0.45, y: 0), width: 0.9)
        #expect(abs(press.coating - 0.9) < 0.01)
        press.expose(mask: circle())
        let middle = Press.rows / 2 * Press.columns
        #expect(press.opening[middle + Press.columns - 1] == 255)
        #expect(press.opening[middle + Press.columns / 2] == 0)
        press.wash(from: CGPoint(x: 0.5, y: 0), to: CGPoint(x: 0.5, y: 1))
        #expect(press.opening[middle + Press.columns / 2] == 255)
        #expect(press.opening[middle + 4] == 0)
        #expect(press.washProgress > 0 && press.washProgress < 1)
        for x in [0.28, 0.72] {
            press.wash(from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: 1))
        }
        #expect(press.washProgress > 0.99)
        var partial = Press()
        partial.prepare(mask: circle(alpha: 0.5))
        #expect((120...135).contains(partial.opening[middle + Press.columns / 2]))
    }

    @Test func registrationAndRecovery() throws {
        var press = Press()
        let design = circle(0.22, 0.27, radius: 0.1)
        press.prepare(mask: design)
        press.load()
        press.flood(from: 1, to: 0)
        press.beginLayer(ink: red, offset: CGPoint(x: 0.24, y: 0.14))
        press.pull(from: 0, to: 1)
        let coded = try JSONEncoder().encode(press)
        let restored = try JSONDecoder().decode(Press.self, from: coded)
        let proof = PrintRenderer.paper(restored, masks: [design], height: 500)
        let bytes = proof.dataProvider!.data! as Data
        let stride = proof.bytesPerRow
        func green(_ x: Int, _ y: Int) -> Int {
            var total = 0
            for dy in -4...4 {
                for dx in -4...4 { total += Int(bytes[stride * (y + dy) + (x + dx) * 4 + 1]) }
            }
            return total / 81
        }
        #expect(green(184, 205) < 160)
        #expect(green(88, 135) > 180)
        press.newScreen()
        #expect(press.layers.count == 1)
        #expect(press.coating == 0)
        #expect(press.layers[0].deposit == restored.layers[0].deposit)
    }

    @Test func smallBeadCannotFillTheWholeScreen() {
        var press = Press()
        press.prepare(mask: circle())
        press.load(amount: 0.2)
        press.flood(from: 1, to: 0)
        #expect(press.bead < 0.001)
        press.beginLayer(ink: red)
        press.pull(from: 0, to: 1)
        #expect(press.coverage > 0 && press.coverage < 1)
    }

    @Test func pressureDeterminesDeliveredMass() {
        var light = ready()
        var firm = light
        light.pull(from: 0, to: 1, pressure: 0.25)
        firm.pull(from: 0, to: 1, pressure: 0.95)
        let center = Press.cells / 2 + Press.columns / 2
        let lightMass = Int(light.layers[0].deposit[center])
        let firmMass = Int(firm.layers[0].deposit[center])
        #expect(lightMass < firmMass)
        #expect(lightMass + Int(light.held[center]) == 255)
        #expect(firmMass + Int(firm.held[center]) == 255)
    }
}
