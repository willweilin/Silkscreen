import CoreGraphics

/// The photograph is 2:3. Its highest cushion starts 54.5% down the image.
/// Preserve its aspect ratio and reveal more wall as the window gets taller.
/// The photograph extends beneath the top and bottom glass controls.
nonisolated struct WallRoomLayout {
    let stage: CGSize
    let photo: CGRect
    let hangingArea: CGRect
    let pointsPerCentimeter: CGFloat

    init(stage: CGSize) {
        self.stage = stage
        let cushionTop = stage.height * 0.805
        let photoHeight = max(stage.width * 1.5, (cushionTop + 140) / 0.545, (stage.height - cushionTop + 218) / 0.455)
        let photoWidth = photoHeight / 1.5
        photo = CGRect(
            x: (stage.width - photoWidth) / 2, y: cushionTop - photoHeight * 0.545,
            width: photoWidth, height: photoHeight)
        hangingArea = CGRect(
            x: stage.width * 0.04, y: stage.height * 0.024,
            width: stage.width * 0.92, height: stage.height * 0.746)
        // The largest 90 cm print with mat and rails must fit entirely above the sofa.
        let largest = WallFinish(frame: .oak, mat: true)
        pointsPerCentimeter = min(hangingArea.width / largest.width, hangingArea.height / largest.height) / 90
    }
}
