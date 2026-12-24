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
        app.launch()
    }

    /// - Parameter label: what the field is called in the language of the app.
    func openSearch(_ label: String) {
        if hasColumns { openSidebar() }
        // Without columns, the field on the overview is a button that opens the real one.
        let field = hasColumns ? app.searchFields.firstMatch : app.buttons[label]
        XCTAssert(field.waitForExistence(timeout: 20))
        field.tap()
        // A new simulator first explains its keyboard, in its own language.
        let keyboardTip = app.buttons.matching(NSPredicate(format: "label IN {'Continue', 'Fortfahren', 'Weiter'}")).firstMatch
        if keyboardTip.waitForExistence(timeout: 3) { keyboardTip.tap() }
    }

    /// Taps the arrow of a folder. The rest of the row opens it.
    func unfold(_ folder: String) {
        let row = app.cells.containing(NSPredicate(format: "label CONTAINS %@", folder)).firstMatch
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    }

    /// Opens an entry of the mailboxes, like "Neueste Mails".
    func openMailbox(_ label: String) {
        openSidebar()
        let entry = app.cells.containing(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
        XCTAssert(entry.waitForExistence(timeout: 20))
        entry.tap()
    }

    func goBack() {
        let button = app.navigationBars.buttons.firstMatch
        XCTAssert(button.waitForExistence(timeout: 20))
        button.tap()
    }

    /// Shows the mailboxes. Without columns, they lie below the screen that is open, which has to be the only one on top.
    /// Next to two other columns, only the iPad has room for them.
    func openSidebar() {
        if !hasColumns { return goBack() }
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
