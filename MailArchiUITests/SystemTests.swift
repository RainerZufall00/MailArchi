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
        // By its place below the number, because the home screen has a button with the same name.
        label("215", in: springboard).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 20, dy: 90)).tap()
        expectSearch()
        takePicture("widget-suche")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        label("215", in: springboard).tap()
        XCTAssert(element("Mails per month").waitForExistence(timeout: 60))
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
        expectSearch()
        takePicture("kurzbefehle-4")
    }

    func testStress() throws {
        try XCTSkipIf(isPad)
        continueAfterFailure = true
        let end = Date.now.addingTimeInterval(20 * 60)
        for round in 1...60 where Date.now < end {
            let start = Date.now
            let widget = round % 2 == 0
            launch(arguments: widget ? [] : ["-noWidget", "YES"])
            openMainScreen("Neueste Mails")
            let list = element("Ihre Fahrkarte nach Lindau").waitForExistence(timeout: 20)
            let listTime = Date.now.timeIntervalSince(start)
            guard list else {
                print("STRESS \(round) widget \(widget) no list \(Int(listTime))")
                takePicture("stress-\(round)")
                continue
            }
            element("Ihre Rechnung").tap()
            let mail = app.webViews.staticTexts["Ihre Rechnung"].waitForExistence(timeout: 60)
            print("STRESS \(round) widget \(widget) list \(list) \(Int(listTime)) mail \(mail) \(Int(Date.now.timeIntervalSince(start)))")
            app.terminate()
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

    /// The search is open, and the user can type at once. A slow Mac needs a while to get there.
    private func expectSearch() {
        XCTAssert(element("How to find more").waitForExistence(timeout: 60))
        waitForKeyboard()
    }

    private func label(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
}
