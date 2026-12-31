import XCTest

@MainActor
final class SilkscreenUITests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(_ orientation: UIDeviceOrientation) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = orientation
        app.launchArguments = ["-uiTesting", "-testFolder", UUID().uuidString]
        app.launch()
    }

    private func capture(_ label: String) {
        let screen = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screen)
        attachment.name = label
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ name: String) {
        let b = app.buttons[name].firstMatch
        if (!b.exists && !b.waitForExistence(timeout: 12))
            || (!b.isHittable && !b.wait(for: \.isHittable, toEqual: true, timeout: 4)) || !b.isEnabled
        {
            capture("Blocked at \(name)")
            XCTFail("\(name) missing, covered or disabled\n\(app.debugDescription)")
            return
        }
        b.tap()
    }

    private func drag(_ x: Double, _ y: Double, to x2: Double, _ y2: Double) {
        let surface = app.descendants(matching: .any)["workSurface"].firstMatch
        guard surface.exists || surface.waitForExistence(timeout: 3) else {
            XCTFail(app.debugDescription)
            return
        }
        // The input view extends above and below the rails to include tool handles.
        func railPoint(_ x: Double, _ y: Double) -> CGVector {
            CGVector(dx: (x + 0.064) / 1.128, dy: (y * 1.215 + 0.127) / 1.469)
        }
        let start = surface.coordinate(withNormalizedOffset: railPoint(x, y))
        let end = surface.coordinate(withNormalizedOffset: railPoint(x2, y2))
        start.press(forDuration: 0.09, thenDragTo: end, withVelocity: 950, thenHoldForDuration: 0.05)
    }

    func testMakeAnEdition() {
        launch(.landscapeLeft)
        capture("01 Launch")
        tap("Make my first print")
        if app.buttons["Mute"].exists { tap("Mute") }
        drag(0.5, 0.148, to: 0.5, 0.092)
        capture("02 Acetate")
        tap("Make screen")
        capture("03 Stretch")
        drag(0.48, 0.15, to: 0.48, 0.96)
        drag(0.50, 1.006, to: 0.50, 0.032)
        capture("04 Coat")
        tap("UV machine")
        capture("05 Bed")
        tap("Close lid")
        capture("06 Closed")
        tap("Switch on")
        tap("Lift film")
        capture("07 Rinse")
        for x in [0.34, 0.5, 0.66] { drag(x, 0.075, to: x, 0.75) }
        tap("Check light")
        capture("08 Stencil")
        tap("Dry screen")
        tap("Open pot")
        capture("09 Knife")
        drag(0.18, 0.87, to: 0.82, 0.87)
        capture("10 Ink")
        drag(0.5, 0.88, to: 0.5, 0.038)
        tap("Slide in paper")
        tap("Lower frame")
        drag(0.5, -0.027, to: 0.5, 0.318)
        capture("11 Partial")
        drag(0.5, 0.973, to: 0.5, 0.26)
        capture("12 Lift")
        tap("Lower again")
        drag(0.5, 0.40, to: 0.5, 0.968)
        tap("Lift frame")
        capture("13 Sun")
        tap("Print blue waves")
        capture("14 Register")
        tap("Use position")
        tap("Open pot")
        tap("Lay ink")
        drag(0.5, 0.92, to: 0.5, 0.03)
        tap("Lower frame")
        drag(0.5, 0.09, to: 0.5, 0.966)
        tap("Lift frame")
        tap("Keep print")
        drag(0.59, 0.87, to: 0.73, 0.89)
        capture("15 Signature")
        tap("Save print")
        capture("16 Saved")
        tap("On my wall")
        XCTAssertTrue(app.buttons["Mat board"].waitForExistence(timeout: 8))
        tap("Mat board")
        capture("17 Wall")
        tap("Close wall preview")
        tap("Studio")
        capture("18 Collection")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Prints"].waitForExistence(timeout: 12))
        tap("storedPrint")
        tap("Print another")
        tap("Screen 1 · Sun")
        tap("Saved ink")
        tap("Forest")
        tap("Done")
        XCTAssertTrue(app.buttons["Forest"].waitForExistence(timeout: 4))
        capture("22 Reuse")
    }

    func testNewFilmAndPractice() {
        launch(.portrait)
        tap("Open studio")
        if app.buttons["Turn sound on"].exists { tap("Turn sound on") }
        tap("Designs")
        tap("Earth in Sight")
        capture("19 Designs")
        tap("Use this angle")
        capture("20 Station")
        tap("Help")
        tap("Two pulls")
        drag(0.5, 0.07, to: 0.5, 0.39)
        tap("Lift frame")
        tap("Next sheet")
        drag(0.5, 0.07, to: 0.5, 0.96)
        tap("Lift frame")
        tap("Compare")
        capture("21 Compare")
        tap("End practice")
        XCTAssertTrue(app.buttons["Make screen"].isEnabled)
    }

    func testStepControlsAndRotation() {
        launch(.portrait)
        tap("Make my first print")
        tap("Make screen")
        tap("Stretch mesh")
        tap("Step controls")
        tap("Apply stroke")
        tap("UV machine")
        tap("Close lid")
        tap("Switch on")
        tap("Lift film")
        tap("Step controls")
        tap("Rinse · Whole screen")
        tap("Done")
        tap("Dry screen")
        tap("Open pot")
        tap("Lay ink")
        tap("Flood stroke")
        tap("Apply stroke")
        tap("Slide in paper")
        tap("Lower frame")
        tap("Pull distance")
        tap("Apply stroke")
        tap("Lift frame")
        XCUIDevice.shared.orientation = .landscapeRight
        tap("Keep print")
        tap("Save print")
        XCTAssertTrue(app.buttons["Share 4K"].waitForExistence(timeout: 4))
        tap("Share 4K")
        let shareActions = app.descendants(matching: .any).matching(
            NSPredicate(
                format: "label IN %@", ["Save to Files", "Copy", "Save Image", "AirDrop", "Save to Photos"])
        )
        XCTAssertTrue(shareActions.firstMatch.waitForExistence(timeout: 30), app.debugDescription)
        capture("23 Share")
    }

    func testDrawingTools() {
        launch(.landscapeLeft)
        tap("Open studio")
        tap("Reference")
        capture("Reference options")
        tap("Done")
        let surface = app.descendants(matching: .any)["workSurface"].firstMatch
        surface.pinch(withScale: 2.8, velocity: 3)
        capture("Pinch")
        XCTAssertFalse(app.buttons["Make screen"].isEnabled)
        XCTAssertFalse(app.buttons["Undo"].isEnabled)
        XCTAssertTrue(app.buttons["Fit film"].exists)
        app.sliders["Pen width"].adjust(toNormalizedSliderPosition: 0.40)
        drag(0.25, 0.5, to: 0.75, 0.5)
        capture("Technical pen")
        tap("Pixel eraser")
        drag(0.5, 0.22, to: 0.5, 0.77)
        capture("Pixel eraser")
        XCTAssertTrue(app.buttons["Make screen"].isEnabled)
        tap("Undo")
        XCTAssertTrue(app.buttons["Fit film"].exists)
        tap("Redo")
        tap("Fit film")
        capture("Fit after drawing")
        tap("Make screen")
        XCTAssertFalse(app.buttons["Reference"].exists)
    }
    func testLocalReference() {
        launch(.portrait)
        tap("Open studio")
        tap("Reference")
        tap("Photos")
        sleep(10)
        capture("Photo library")
        let first = app.cells.firstMatch
        guard first.waitForExistence(timeout: 10) else { capture("No cell"); return }
        print(first.label)
        first.tap()
        let opacity = app.sliders["Reference opacity"]
        XCTAssertTrue(opacity.waitForExistence(timeout: 20))
        opacity.adjust(toNormalizedSliderPosition: 0.74)
        capture("Reference at 74")
        tap("Done")
        drag(0.25, 0.5, to: 0.75, 0.5)
        capture("Trace")
        tap("Make screen")
        tap("Undo")
        tap("Reference")
        tap("Remove reference")
        capture("Removed")
    }
}
