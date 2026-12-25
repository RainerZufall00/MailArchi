import XCTest

/// A test that uses the demo. Its pictures end up in build/screenshots, see ci_scripts/ui_tests.sh.
@MainActor
class DemoTestCase: XCTestCase {
    var app: XCUIApplication!
    /// Goes into the names of the pictures, like "dark".
    var look = "light"

    var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    /// Whether mailboxes, list and mail stand side by side. Otherwise they lie on top of each other.
    var hasColumns: Bool { isPad }
    /// Starts the names of the pictures.
    var device: String { isPad ? "ipad" : "iphone" }

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
    }

    override func tearDown() async throws {
        // Without a Mac at hand, this is the only way to see what was on the screen instead.
        guard let testRun, testRun.failureCount > 0, let test = name.split(separator: " ").last?.dropLast() else { return }
        takePicture("fehler-\(test)")
    }

    func launch(demo: Bool = true, tour: Bool = false, language: String = "de", arguments: [String] = []) {
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "de" ? "de_DE" : "en_GB",
                               "-fakeLanguageModel", "-hasSeenTour", tour ? "NO" : "YES"] + (demo ? ["-demo"] : []) + arguments
        // XCTest logs every element that it looks at, from inside the app, and waits until the Mac has written it down.
        // On a busy Mac, that took minutes, and the test timed out.
        app.launchEnvironment = ["OS_ACTIVITY_MODE": "disable", "OS_ACTIVITY_DT_MODE": "NO"]
        app.launch()
    }

    /// - Parameter label: what the field is called in the language of the app.
    func openSearch(_ label: String) {
        if hasColumns { openSidebar() }
        // Without columns, the field on the main screens is a button that opens the real one.
        let field = hasColumns ? app.searchFields.firstMatch : app.buttons[label]
        XCTAssert(field.waitForExistence(timeout: 20))
        field.tap()
        skipKeyboardTip()
        waitForKeyboard()
    }

    /// Text that arrives before the keyboard gets lost, and a slow Mac takes its time to show it.
    func waitForKeyboard() {
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 30))
    }

    /// A new simulator first explains its keyboard, in its own language.
    func skipKeyboardTip(in app: XCUIApplication? = nil) {
        let button = (app ?? self.app).buttons.matching(NSPredicate(format: "label IN {'Continue', 'Fortfahren', 'Weiter'}")).firstMatch
        if button.waitForExistence(timeout: 3) { button.tap() }
    }

    /// Taps the arrow of a folder. The rest of the row opens it.
    func unfold(_ folder: String) {
        let row = app.cells.containing(NSPredicate(format: "label CONTAINS %@", folder)).firstMatch
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    }

    /// Opens the overview or the newest mails.
    func openMainScreen(_ label: String) {
        XCTAssert(element(label).waitForExistence(timeout: 20))
        if hasColumns {
            openSidebar()
            return app.cells.containing(NSPredicate(format: "label CONTAINS %@", label)).firstMatch.tap()
        }
        if app.tabBars.firstMatch.exists { return app.tabBars.buttons[label].tap() }
        // The iPhone Duo has its tabs at the right edge, and they are no tab bar for tests. A title can have the same name.
        let matches = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
        matches.allElementsBoundByIndex.max { $0.frame.midX < $1.frame.midX }?.tap()
    }

    func goBack() {
        let button = app.navigationBars.buttons.firstMatch
        XCTAssert(button.waitForExistence(timeout: 20))
        button.tap()
    }

    /// Shows the mailboxes. Without columns, this needs a main screen. Next to two other columns, only the iPad has room
    /// for them.
    func openSidebar() {
        if !hasColumns { return app.buttons["mailboxes"].firstMatch.tap() }
        XCTAssert(app.cells.firstMatch.waitForExistence(timeout: 20))
        if app.searchFields.firstMatch.waitForExistence(timeout: isPad ? 20 : 2) { return }
        let button = app.buttons["ToggleSidebar"]
        if button.exists { button.tap() } else { app.navigationBars.buttons.firstMatch.tap() }
    }

    /// The first element whose label contains the text, whatever kind it is.
    func element(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func takePicture(_ name: String) {
        // Lets transitions and web views finish, so that pictures of the same state look the same.
        Thread.sleep(forTimeInterval: 1.5)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "\(device)-\(look)-\(name)"
        picture.lifetime = .keepAlways
        add(picture)
    }
}
