import CoreGraphics
import Foundation
import Testing

@testable import Silkscreen

@MainActor
struct SignatureTests {
    @Test func signingKeepsInkOnThePaperAndLeavesTheNameAlone() throws {
        let studio = Studio()
        studio.work.stage = .rack
        let name = CGPoint(x: 0.2, y: 0.93)
        studio.begin(name, force: 0.8)
        #expect(!studio.touching && studio.undoStack.isEmpty)
        #expect(studio.work.signature.isEmpty)

        let start = CGPoint(x: 0.65, y: 0.93)
        let outside = CGPoint(x: 1.08, y: 1.13)
        studio.begin(start, force: 0.8)
        studio.drag(outside, force: 1)
        studio.end(outside)
        let stroke = try #require(studio.work.signature.first)
        #expect(stroke.points.first == start)
        #expect(stroke.points.last == PrintMargin.penPoint(outside))
        #expect(stroke.points.allSatisfy { PrintMargin.signingArea.contains($0) })
    }

    @Test func longNameAndOversizedLegacySignatureOccupySeparateColumns() throws {
        var work = Impression()
        work.edition = String(repeating: "W", count: 22)
        work.signature = [
            Mark(points: [.init(x: -0.12, y: 0.84), .init(x: 1.11, y: 1.08)], width: 0.026)
        ]
        let sheet = work.printImage(height: 1000)
        let data = try #require(sheet.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        var title = CGRect.null
        var signature = CGRect.null
        for y in 820..<sheet.height {
            let row = y * sheet.bytesPerRow
            for x in 0..<sheet.width where bytes[row + x * 4] < 180 {
                let pixel = CGRect(x: x, y: y, width: 1, height: 1)
                if x < sheet.width / 2 { title = title.union(pixel) } else { signature = signature.union(pixel) }
            }
        }
        // The artwork should fill both columns, with a visible gap and breathing room at the edges.
        #expect(title.width > 290 && title.minX >= 64 && title.maxX < 400)
        #expect(signature.width > 290 && signature.minX > 420 && signature.maxX < 760)
        #expect(signature.minY > 860 && signature.maxY < 980)
    }
}
