import XCTest

/// A test that uses the demo. Its pictures end up in build/screenshots, see ci_scripts/ui_tests.sh.
@MainActor
class DemoTestCase: XCTestCase {
    var app: XCUIApplication!
    /// Goes into the names of the pictures, like "dark".
    var look = "light"

    var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    /// Whether folders, list and mail stand side by side. Otherwise there are tabs.
    var hasColumns: Bool { isPad }
    /// Starts the names of the pictures.
    var device: String { isPad ? "ipad" : "iphone" }

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
    }

    func launch(demo: Bool = true, tour: Bool = false, language: String = "de", arguments: [String] = []) {
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "de" ? "de_DE" : "en_GB",
                               "-fakeLanguageModel", "-hasSeenTour", tour ? "NO" : "YES"] + (demo ? ["-demo"] : []) + arguments
        app.launch()
    }

    /// - Parameter label: what the field is called in the language of the app.
    func openSearch(_ label: String) {
        // With tabs, the field on the start screen is a button that opens the real one.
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

    func openOverview(_ label: String = "Überblick") {
        let tab = hasColumns ? element(label) : app.tabBars.buttons[label]
        XCTAssert(tab.waitForExistence(timeout: 20))
        tab.tap()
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
