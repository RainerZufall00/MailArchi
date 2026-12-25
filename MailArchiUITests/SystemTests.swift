import XCTest

/// Uses what the app adds to the system: its widget and its shortcut. They speak the language of the simulator, English.
final class SystemTests: DemoTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    func testWidget() throws {
        try prepare()
        // Holding an empty place starts the editing.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 3)
        springboard.buttons["Edit"].firstMatch.tap()
        springboard.buttons["Add Widget"].firstMatch.tap()
        let field = springboard.searchFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 20))
        field.tap()
        skipKeyboardTip(in: springboard)
        field.typeText("MailArchi")
        springboard.cells.containing(NSPredicate(format: "label CONTAINS 'MailArchi'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 10)
        takePicture("widget-klein")
        springboard.swipeLeft()
        takePicture("widget-mittel")
        springboard.swipeRight()
        Thread.sleep(forTimeInterval: 5)
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        springboard.buttons["Done"].firstMatch.tap()
        // The numbers come from the app, which has shown them before.
        let hasNumbers = label("215", in: springboard).waitForExistence(timeout: 20)
        takePicture("widget-startbildschirm")
        XCTAssert(hasNumbers)
        // The widget has the label "Search mails", what looks like its search field only "Search".
        springboard.staticTexts["Search"].firstMatch.tap()
        XCTAssert(element("How to find more").waitForExistence(timeout: 20))
        takePicture("widget-suche")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        label("215", in: springboard).tap()
        XCTAssert(app.wait(for: .runningForeground, timeout: 20))
        takePicture("widget-zahl")
    }

    func testShortcut() throws {
        try prepare()
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        shortcuts.launch()
        let welcome = shortcuts.buttons["Continue"]
        if welcome.waitForExistence(timeout: 20) { welcome.tap() }
        Thread.sleep(forTimeInterval: 3)
        // What apps offer is one level up from the own shortcuts.
        shortcuts.navigationBars.buttons.firstMatch.tap()
        takePicture("kurzbefehle-1")
        shortcuts.swipeUp()
        takePicture("kurzbefehle-2")
        label("MailArchi", in: shortcuts).tap()
        takePicture("kurzbefehle-3")
        label("Search mails", in: shortcuts).tap()
        XCTAssert(element("How to find more").waitForExistence(timeout: 20))
        takePicture("kurzbefehle-4")
    }

    func testProbe() throws {
        launch()
        openMainScreen("Neueste Mails")
        XCTAssert(element("Ihre Rechnung").waitForExistence(timeout: 20))
        element("Ihre Rechnung").tap()
        XCTAssert(element("Rechnung.pdf").waitForExistence(timeout: 10))
        for (number, name) in ["Drucken", "Als PDF teilen"].enumerated() {
            app.buttons["Teilen"].firstMatch.tap()
            XCTAssert(app.buttons[name].waitForExistence(timeout: 10))
            // Doesn't wait for the app to stand still.
            app.buttons[name].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            for seconds in [2, 4, 8, 16] {
                Thread.sleep(forTimeInterval: Double(seconds) / 2)
                takePicture("probe-\(number)-\(seconds)")
            }
            let close = app.buttons.matching(NSPredicate(format: "label IN {'Schließen', 'Abbrechen', 'Close', 'Cancel'}")).firstMatch
            if close.waitForExistence(timeout: 5) { close.tap() }
            Thread.sleep(forTimeInterval: 2)
            takePicture("probe-\(number)-zu")
        }
    }

    /// Lets the demo count its mails and register its shortcut, and goes to the home screen.
    private func prepare() throws {
        try XCTSkipIf(isPad)
        look = "english"
        launch(language: "en")
        XCTAssert(element("Mails per month").waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 3)
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
    }

    private func label(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
}
