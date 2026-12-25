import XCTest

/// Uses what the app adds to the system: its widget and its shortcut. They speak the language of the simulator, English.
final class SystemTests: DemoTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    func testWidget() throws {
        try XCTSkipIf(isPad)
        look = "english"
        launch(language: "en")
        XCTAssert(element("Mails per month").waitForExistence(timeout: 20))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        // Holding an empty place starts the editing.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 3)
        takePicture("widget-1")
        springboard.buttons["Edit"].firstMatch.tap()
        springboard.buttons["Add Widget"].firstMatch.tap()
        let field = springboard.searchFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 20))
        field.tap()
        field.typeText("MailArchi")
        takePicture("widget-2")
        springboard.cells.containing(NSPredicate(format: "label CONTAINS 'MailArchi'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 5)
        takePicture("widget-klein")
        springboard.swipeLeft()
        takePicture("widget-mittel")
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        springboard.buttons["Done"].firstMatch.tap()
        // The numbers come from the app, which has shown them before.
        let numbers = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'As of'")).firstMatch
        let hasNumbers = numbers.waitForExistence(timeout: 20)
        takePicture("widget-startbildschirm")
        XCTAssert(hasNumbers)
        springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Search old mails'")).firstMatch.tap()
        XCTAssert(app.wait(for: .runningForeground, timeout: 20))
        takePicture("widget-app")
    }

    func testShortcut() throws {
        try XCTSkipIf(isPad)
        look = "english"
        launch(language: "en")
        XCTAssert(element("Mails per month").waitForExistence(timeout: 20))
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        shortcuts.launch()
        let welcome = shortcuts.buttons["Continue"]
        if welcome.waitForExistence(timeout: 20) { welcome.tap() }
        Thread.sleep(forTimeInterval: 5)
        takePicture("kurzbefehle-1")
        // What apps offer is not among the own shortcuts, but the search finds it.
        let button = shortcuts.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Search mails'")).firstMatch
        if !button.exists {
            shortcuts.swipeDown()
            let field = shortcuts.searchFields.firstMatch
            if field.waitForExistence(timeout: 5) {
                field.tap()
                field.typeText("MailArchi")
            }
            Thread.sleep(forTimeInterval: 5)
            takePicture("kurzbefehle-2")
        }
        XCTAssert(button.waitForExistence(timeout: 20))
        button.tap()
        Thread.sleep(forTimeInterval: 5)
        takePicture("kurzbefehle-3")
        springboard.typeText("invoice\n")
        Thread.sleep(forTimeInterval: 5)
        takePicture("kurzbefehle-4")
    }

    /// Shows what Siri makes of the phrase, as far as the simulator has it.
    func testSiri() throws {
        try XCTSkipIf(isPad)
        look = "english"
        launch(language: "en")
        XCTAssert(element("Mails per month").waitForExistence(timeout: 20))
        XCUIDevice.shared.siriService.activate(voiceRecognitionText: "Search mails in MailArchi")
        Thread.sleep(forTimeInterval: 8)
        takePicture("siri")
    }
}
