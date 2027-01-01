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
            || (!b.isHittable && !b.wait(for: \.isHittable, toEqual: true, timeout: 4))
            || (!b.isEnabled && !b.wait(for: \.isEnabled, toEqual: true, timeout: 4))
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

    private func element(_ name: String) -> XCUIElement {
        let target = app.descendants(matching: .any)[name].firstMatch
        if !target.waitForExistence(timeout: 12) {
            capture("Missing " + name)
            XCTFail("Missing " + name)
        }
        return target
    }

    private func gesture(_ item: XCUIElement, _ x: Double, _ y: Double, _ u: Double, _ v: Double) {
        item.coordinate(withNormalizedOffset: .init(dx: x, dy: y)).press(
            forDuration: 0.12, thenDragTo: item.coordinate(withNormalizedOffset: .init(dx: u, dy: v)),
            withVelocity: 550, thenHoldForDuration: 0.1)
    }

    private func loadInk(_ color: String) {
        let ink = element(color)
        capture("Ink tray " + color)
        ink.tap()
        let pot = element("inkPot")
        capture("Lid " + color)
        gesture(pot, 0.5, 0.5, 0.51, -0.36)
        capture("Knife " + color)
        drag(0.07, 0.889, to: 0.93, 0.889)
        capture("Bead " + color)
        drag(0.50, 1.01, to: 0.50, 0.017)
    }

    func testMakeAnEdition() {
        launch(.landscapeLeft)
        capture("01 Launch")
        tap("Tutorial")
        capture("Welcome tutorial")
        XCTAssertFalse(app.buttons["Try it now"].exists)
        for _ in 0..<4 { tap("Next") }
        tap("Start tutorial print")
        if app.buttons["Mute"].exists { tap("Mute") }
        drag(0.5, 0.148, to: 0.5, 0.092)
        capture("02 Acetate")
        tap("Make screen")
        capture("03 Stretch")
        drag(0.48, 0.15, to: 0.48, 0.96)
        drag(0.50, 1.006, to: 0.50, 0.032)
        capture("04 Coat")
        tap("UV machine")
        let lid = element("uvLid")
        capture("05 Bed")
        gesture(lid, 0.50, 0.50, 1.82, 1.12)
        capture("06 Closed")
        tap("uvPower")
        let film = element("uvPeel")
        capture("06 Peel")
        gesture(film, 0.5, 0.5, 0.5, -0.28)
        let hose = element("hose")
        capture("07 Rinse")
        let end = element("workSurface").coordinate(withNormalizedOffset: .init(dx: 0.49, dy: 0.46))
        hose.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.15, thenDragTo: end, withVelocity: 430, thenHoldForDuration: 0.38)
        XCTAssertTrue(app.buttons["Dry screen"].isEnabled)
        for x in [0.34, 0.5, 0.66] { drag(x, 0.075, to: x, 0.75) }
        capture("08 Stencil")
        tap("Dry screen")
        loadInk("Vermilion")
        tap("Slide in paper")
        capture("10 Ready")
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
        loadInk("Ultramarine")
        drag(0.5, 0.09, to: 0.5, 0.966)
        tap("Lift frame")
        tap("Keep print")
        drag(0.59, 0.87, to: 0.73, 0.89)
        capture("15 Signature")
        tap("Save print")
        capture("16 Saved")
        tap("On my wall")
        XCTAssertTrue(app.buttons["Mat board"].waitForExistence(timeout: 8))
        tap("Black")
        tap("Mat board")
        capture("17 Wall")
        tap("Close wall preview")
        tap("Bench")
        capture("18 Collection")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Prints"].waitForExistence(timeout: 12))
        tap("storedPrint")
        tap("Print another")
        tap("Screen 1 · Sun")
        _ = element("Forest")
        tap("Forest")
        _ = element("inkPot")
        capture("22 Reuse")
    }

    func testNewFilmAndPractice() {
        launch(.portrait)
        tap("Studio")
        element("New Print").press(forDuration: 0.8)
        tap("Earth in Sight")
        capture("19 Designs")
        tap("Use this angle")
        capture("20 Station")
        tap("Info")
        XCTAssertTrue(app.staticTexts["Practice a step"].waitForExistence(timeout: 5))
        app.staticTexts["Practice a step"].swipeUp()
        XCTAssertFalse(app.buttons["My design"].exists)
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

    func testRotationAndShare() {
        launch(.portrait)
        tap("Studio")
        tap("New Print")
        tap("Info")
        tap("Pull")
        drag(0.5, 0.03, to: 0.5, 0.99)
        tap("Lift frame")
        XCUIDevice.shared.orientation = .landscapeRight
        tap("Keep print")
        tap("Save print")
        tap("Bench")
        tap("storedPrint")
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 4))
        tap("Share")
        let shareActions = app.descendants(matching: .any).matching(
            NSPredicate(
                format: "label IN %@", ["Save to Files", "Copy", "Save Image", "AirDrop", "Save to Photos"])
        )
        XCTAssertTrue(shareActions.firstMatch.waitForExistence(timeout: 30), app.debugDescription)
        capture("23 Share")
    }

    func testDrawingTools() {
        launch(.landscapeLeft)
        tap("Studio")
        tap("New Print")
        XCTAssertFalse(app.buttons["Photo print"].exists)
        XCTAssertTrue(app.buttons["Fill"].exists)
        capture("Drawing tools")
        tap("Fill")
        capture("Fill tool")
        element("workSurface").tap()
        XCTAssertTrue(
            app.staticTexts["That area is open. Close the gap with the pen first."].waitForExistence(timeout: 4))
        tap("Pen")
        let surface = app.descendants(matching: .any)["workSurface"].firstMatch
        XCTAssertFalse(app.buttons["Detail zoom"].exists)
        surface.pinch(withScale: 1.6, velocity: 3)
        capture("Pinch")
        XCTAssertFalse(app.buttons["Make screen"].isEnabled)
        XCTAssertFalse(app.buttons["Undo"].isEnabled)
        XCTAssertFalse(app.buttons["Fit film"].exists)
        app.sliders["Pen width"].adjust(toNormalizedSliderPosition: 0.40)
        drag(0.25, 0.5, to: 0.75, 0.5)
        capture("Technical pen")
        tap("Pixel eraser")
        drag(0.5, 0.22, to: 0.5, 0.77)
        capture("Pixel eraser")
        XCTAssertTrue(app.buttons["Make screen"].isEnabled)
        tap("Undo")
        XCTAssertFalse(app.buttons["Fit film"].exists)
        tap("Redo")
        surface.pinch(withScale: 0.7, velocity: -2)
        capture("Fit after drawing")
        tap("Make screen")
        XCTAssertFalse(app.buttons["Image"].exists)
    }
    func testTutorialAndBench() {
        launch(.landscapeLeft)
        tap("Studio")
        _ = element("New Print")
        capture("New bench")
        tap("Tutorial")
        XCTAssertTrue(app.staticTexts["Draw on clear film"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Open the stencil"].waitForExistence(timeout: 5))
        capture("Tutorial stencil")
        tap("Next")
        tap("Next")
        tap("Next")
        capture("Tutorial lift")
        tap("Start tutorial print")
        tap("Bench")
        let draft = app.buttons["savedDraft"].firstMatch
        XCTAssertTrue(draft.waitForExistence(timeout: 10))
        capture("Draft on bench")
        draft.tap()
        tap("Bench")
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        let dest = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.91))
        let center = draft.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.06, thenDragTo: dest, withVelocity: 650, thenHoldForDuration: 0.2)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(draft.isHittable)
        center.press(
            forDuration: 0.64, thenDragTo: dest, withVelocity: 650, thenHoldForDuration: 0.45)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        capture("Trash confirmation")
        tap("Cancel")
        XCTAssertTrue(draft.exists)
    }

    func testOffsetCoatAndSplitInk() {
        launch(.landscapeLeft)
        tap("Studio")
        tap("New Print")
        tap("Info")
        tap("Coat")
        drag(0.5, 1.01, to: 0.66, 0.86)
        drag(0.66, 0.86, to: 0.66, 0.37)
        capture("Missed edge")
        tap("Coat again")
        drag(0.5, 1.007, to: 0.50, 0.045)
        capture("Second coat")
        tap("End practice")
        tap("Info")
        tap("Align")
        tap("Use position")
        tap("Ultramarine")
        gesture(element("inkPot"), 0.5, 0.5, 0.51, -0.36)
        drag(0.13, 0.92, to: 0.43, 0.92)
        drag(0.68, 0.92, to: 0.98, 0.92)
        capture("Two beads")
        drag(0.54, 1.028, to: 0.54, 0.50)
        capture("Partial flood")
        drag(0.54, 0.51, to: 0.54, 0.034)
        drag(0.54, 0.053, to: 0.54, 0.99)
        tap("Lift frame")
        XCTAssertTrue(
            app.staticTexts["The blade went all the way. Gaps in the ink left bare paper."].waitForExistence(
                timeout: 5))
        XCTAssertFalse(app.buttons["Lower again"].exists)
        capture("Dry strip")
        tap("End practice")
        XCTAssertFalse(app.buttons["Make screen"].isEnabled)
    }
}
