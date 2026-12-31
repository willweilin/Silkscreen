import UIKit
import XCTest

@testable import Silkscreen

final class PhotoPrintTests: XCTestCase {
    @MainActor
    func testThreeEditableEditions() throws {
        for index in 0..<3 {
            try autoreleasepool {
                let source = try XCTUnwrap(Studies.image(index))
                let map = try PhotoMap(
                    source, threshold: Studies.thresholds[index], grain: 0.155, palette: PopPalette.presets[index],
                    height: 2560)
                XCTAssertGreaterThan(map.channels.count, 3)
                let base = try map.printSheet(colour: false)
                XCTAssertEqual(base.press.layers.count, 1)
                XCTAssertEqual(base.press.layers[0].ink, PopPalette.carbon.rgb)
                let archive = try PropertyListEncoder().encode(base)
                let loaded = try PropertyListDecoder().decode(Impression.self, from: archive)
                let plan = try XCTUnwrap(loaded.pendingColours)
                let full = try plan.printSheet(base: loaded, colour: true)
                XCTAssertEqual(full.press.layers.count, map.channels.count)
                XCTAssertEqual(full.films.count, map.channels.count)
                XCTAssertEqual(full.press.layers[0].deposit, base.press.layers[0].deposit)
                XCTAssertNil(full.pendingColours)
                let sheet = full.printImage(height: 4096)
                XCTAssertEqual(sheet.width, 3277)
                XCTAssertEqual(sheet.height, 4096)
                let attachment = XCTAttachment(image: UIImage(cgImage: sheet), quality: .original)
                attachment.name = Studies.names[index]
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }

    @MainActor
    func testColourCopyKeepsSignedOriginal() throws {
        let map = try PhotoMap(
            try XCTUnwrap(Studies.image(0)), threshold: 0.28, grain: 0.15, palette: PopPalette.presets[0],
            height: 640)
        var original = try map.printSheet(colour: false)
        original.stage = .kept
        original.edition = "1 / 4"
        let copy = try XCTUnwrap(original.pendingColours).printSheet(base: original, colour: true)
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertEqual(copy.stage, .reveal)
        XCTAssertEqual(copy.edition, "")
        XCTAssertEqual(copy.press.layers.first?.deposit, original.press.layers.first?.deposit)
        XCTAssertEqual(original.edition, "1 / 4")
        XCTAssertEqual(original.press.layers.count, 1)
        XCTAssertNotNil(original.pendingColours)
    }

    @MainActor
    func testThresholdGrainOrientationAndHiddenInk() throws {
        let source = try XCTUnwrap(Studies.image(0))
        func make(_ t: Double, _ g: Double) throws -> PhotoMap {
            try PhotoMap(source, threshold: t, grain: g, palette: PopPalette.presets[0], height: 640)
        }
        var a = try make(0.32, 0.1)
        let b = try make(0.67, 0.1)
        XCTAssertLessThan(a.classes.filter { $0 == 1 }.count, b.classes.filter { $0 == 1 }.count)
        XCTAssertEqual(a.classes, try make(0.32, 0.1).classes)
        XCTAssertNotEqual(a.classes, try make(0.32, 0.3).classes)
        let plate = try a.stencil(1).mask(640)
        let data = try XCTUnwrap(plate.dataProvider?.data)
        let bytes = try XCTUnwrap(CFDataGetBytePtr(data))
        for i in stride(from: 0, to: a.classes.count, by: 709) {
            XCTAssertEqual(
                bytes[(i / a.width) * plate.bytesPerRow + 4 * (i % a.width) + 3] > 127, a.classes[i] == 1)
        }
        a.palette.hidden.insert(2)
        let result = try a.printSheet(colour: true)
        XCTAssertEqual(result.films.count, a.channels.count - 1)
        XCTAssertFalse(result.press.layers.contains { $0.ink == a.palette.inks[0] })
    }
}
