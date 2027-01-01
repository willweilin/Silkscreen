import CoreGraphics
import Foundation
import Testing

@testable import Silkscreen

struct WallSettingsTests {
    @Test func restoredChoiceMatchesEveryFrameAndMatCombination() throws {
        for frame in WallFrame.allCases {
            for mat in [true, false] {
                let style = WallSettings(finish: WallFinish(frame: frame, mat: mat), height: 72)
                let data = try JSONEncoder().encode(style)
                let restored = try JSONDecoder().decode(WallSettings.self, from: data)
                #expect(restored == style)
            }
        }
    }

    @Test func homeUsesTheFramedArtworkWithoutAlteringTheSheet() throws {
        let context = try #require(
            CGContext(
                data: nil, width: 336, height: 420, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let sheet = try #require(context.makeImage())
        let unframed = WallSettings(finish: WallFinish(frame: .paper))
        #expect(unframed.preview(sheet) === sheet)
        let framed = WallSettings(finish: WallFinish(frame: .black, mat: true)).preview(sheet)
        #expect(framed.height == sheet.height)
        #expect(framed.width == 350)
        #expect(sheet.width == 336)
    }

    @Test func frameStaysAboveTheCushionsAsTheWindowChanges() {
        let stages = [
            CGSize(width: 1194, height: 635), CGSize(width: 834, height: 1030),
            CGSize(width: 320, height: 610), CGSize(width: 620, height: 280)
        ]
        for stage in stages {
            let layout = WallRoomLayout(stage: stage)
            let cushionTop = layout.photo.minY + layout.photo.height * 0.545
            #expect(layout.hangingArea.maxY < cushionTop)
            #expect(layout.photo.minY <= -139)
            #expect(layout.photo.maxY >= stage.height + 217)
            #expect(layout.photo.width >= stage.width - 0.001)
            for frame in WallFrame.allCases {
                let finish = WallFinish(frame: frame)
                let paper = layout.pointsPerCentimeter * 90
                #expect(finish.width * paper <= layout.hangingArea.width + 0.001)
                #expect(finish.height * paper <= layout.hangingArea.height + 0.001)
            }
        }
    }
}
