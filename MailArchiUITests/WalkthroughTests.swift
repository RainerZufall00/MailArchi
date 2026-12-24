import XCTest

/// Walks through the demo and takes a picture of every screen. The pictures end up in build/screenshots,
/// see ci_scripts/ui_tests.sh.
@MainActor
final class WalkthroughTests: XCTestCase {
    private var app: XCUIApplication!
    /// Goes into the names of the pictures, like "dark".
    private var look = "light"

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
    }

    // MARK: Tests

    func testTour() throws {
        launch(demo: false, tour: true)
        XCTAssert(element("Überspringen").waitForExistence(timeout: 20))
        showTour()
        // The launch argument fixes the setting that remembers the tour. So only the sheet in the settings can end.
        app.terminate()
        launch()
        app.buttons["Einstellungen"].firstMatch.tap()
        XCTAssert(element("Offline-Speicher").waitForExistence(timeout: 10))
        app.swipeUp()
        element("Funktionen ansehen").tap()
        XCTAssert(element("Überspringen").waitForExistence(timeout: 10))
        app.buttons["Überspringen"].tap()
        XCTAssert(element("Überspringen").waitForNonExistence(timeout: 10))
    }

    func testConnecting() throws {
        launch(demo: false)
        let address = app.textFields.firstMatch
        XCTAssert(address.waitForExistence(timeout: 20))
        takePicture("verbinden")

        address.tap()
        address.typeText("http://archiv.example.org\n")
        app.secureTextFields.firstMatch.typeText("ma_test\n")
        XCTAssert(element("Diese Adresse braucht HTTPS").waitForExistence(timeout: 10))
        takePicture("verbinden-fehler")

        // The explanation has moved the button below the edge of the screen.
        app.swipeUp()
        element("Mit Beispielmails ausprobieren").tap()
        XCTAssert(element("Ihre Fahrkarte nach Lindau").waitForExistence(timeout: 10))
    }

    func testReading() throws {
        launch()
        XCTAssert(element("Ihre Fahrkarte nach Lindau").waitForExistence(timeout: 20))
        takePicture("start")

        element("Ihre Rechnung").tap()
        XCTAssert(element("Rechnung.pdf").waitForExistence(timeout: 10))
        XCTAssertFalse(element("logo.png").exists, "The logo is part of the text")
        XCTAssert(app.webViews.staticTexts["Ihre Rechnung"].waitForExistence(timeout: 20))
        takePicture("mail-html")

        element("Rechnung.pdf").tap()
        // The preview comes from another process and is empty at first. Its text isn't always readable for tests.
        _ = element("Beispieldokument").waitForExistence(timeout: 20)
        takePicture("anhang")
    }

    func testInvoice() throws {
        launch()
        XCTAssert(element("E-Rechnung für Ihr Fahrrad").waitForExistence(timeout: 20))
        element("E-Rechnung für Ihr Fahrrad").tap()
        XCTAssert(element("xrechnung.xml").waitForExistence(timeout: 10))
        element("xrechnung.xml").tap()
        _ = element("Beispieldokument").waitForExistence(timeout: 20)
        takePicture("e-rechnung")
    }

    func testOrder() throws {
        launch()
        XCTAssert(element("Ihre Fahrkarte nach Lindau").waitForExistence(timeout: 20))
        // On the iPhone, the last filter is beyond the edge of the screen.
        if !isPad { app.buttons["Zeitraum"].swipeLeft() }
        app.buttons["Sortierung"].tap()
        app.buttons["Älteste zuerst"].tap()
        XCTAssert(element("Älteste zuerst entfernen").waitForExistence(timeout: 10))
        XCTAssert(element("Ihre Fahrkarte nach Lindau").waitForNonExistence(timeout: 10))
        takePicture("aelteste")
    }

    func testPlainMailAndNeighbors() throws {
        launch()
        let mail = element("Feiertage bei uns")
        XCTAssert(mail.waitForExistence(timeout: 20))
        mail.tap()
        XCTAssert(element("Braucht ihr noch Stühle").waitForExistence(timeout: 10))
        takePicture("mail-text")
        app.buttons["Vorherige Mail"].tap()
        XCTAssert(element("Wagen 7, Platz 42").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Vorherige Mail"].isEnabled)
    }

    func testSearching() throws {
        launch()
        let field = app.searchFields.firstMatch
        // The field on the start screen of the iPhone is a button that opens the real one.
        let start = isPad ? field : app.buttons["Alte Mails durchsuchen"]
        XCTAssert(start.waitForExistence(timeout: 20))
        start.tap()
        // A new simulator first explains its keyboard, in its own language.
        let keyboardTip = app.buttons["Continue"]
        if keyboardTip.waitForExistence(timeout: 3) { keyboardTip.tap() }
        XCTAssert(element("So findest du mehr").waitForExistence(timeout: 10))
        takePicture("suche-leer")

        field.typeText("Rechnung von Hellstrom letztes Jahr")
        XCTAssert(element("Als Satz verstehen").waitForExistence(timeout: 10))
        takePicture("suche-satz")
        element("Als Satz verstehen").tap()
        XCTAssert(element("hellstrom entfernen").waitForExistence(timeout: 10))
        let count = hits()
        XCTAssertGreaterThan(count, 0)
        takePicture("treffer")

        XCTAssert(element("im Text suchen").exists)
        element("hellstrom entfernen").tap()
        XCTAssert(element("hellstrom entfernen").waitForNonExistence(timeout: 10))
        XCTAssertGreaterThan(hits(), count, "Without the sender there are more invoices")

        // Everything the search field sends goes through `SearchText`. This would find every mail otherwise.
        field.tap()
        field.typeText("???\n")
        XCTAssert(element("Keine Treffer").waitForExistence(timeout: 10))
        takePicture("keine-treffer")
    }

    func testFolders() throws {
        launch()
        if !isPad { app.tabBars.buttons["Ordner"].tap() }
        XCTAssert(element("Familie").waitForExistence(timeout: 20))
        takePicture("ordner")

        // A folder with subfolders opens like any other, only its arrow unfolds it.
        element("Rechnungen").tap()
        XCTAssert(element("Rechnungen entfernen").waitForExistence(timeout: 10))
        if !isPad { app.navigationBars.buttons.element(boundBy: 0).tap() }
        let row = app.cells.containing(NSPredicate(format: "label CONTAINS 'Rechnungen'")).firstMatch
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssert(element("Strom").waitForExistence(timeout: 10))
        takePicture("ordner-offen")

        element("Familie").tap()
        XCTAssert(element("Treffen am Wochenende").waitForExistence(timeout: 10))
        takePicture("ordner-familie")
    }

    func testOverview() throws {
        launch()
        openOverview()
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        takePicture("ueberblick")
        app.buttons["Jahre"].tap()
        XCTAssert(element("Mails pro Jahr").waitForExistence(timeout: 10))
        takePicture("ueberblick-jahre")
        app.swipeUp()
        XCTAssert(element("Häufigste Absender").exists)
        takePicture("ueberblick-unten")
        app.swipeDown()
        element("Mails zeigen").tap()
        XCTAssert(element("Ihre Fahrkarte nach Lindau").waitForExistence(timeout: 10))
    }

    /// The overview has two columns, everything else three. The way back must not end on an empty screen.
    func testOverviewInPortrait() throws {
        try XCTSkipUnless(isPad)
        launch()
        openOverview()
        XCUIDevice.shared.orientation = .portrait
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        takePicture("ueberblick-hochkant")
        element("Mails zeigen").tap()
        let mail = element("Ihre Fahrkarte nach Lindau")
        XCTAssert(mail.waitForExistence(timeout: 10))
        takePicture("treffer-hochkant")
        XCTAssert(mail.isHittable)
    }

    /// Changing the columns builds the sidebar anew. The picture shows whether the tapped folder is still in sight.
    func testSidebarKeepsItsPlace() throws {
        try XCTSkipUnless(isPad)
        look = "large"
        launch(arguments: largeType)
        openOverview()
        XCTAssert(element("Familie").waitForExistence(timeout: 20))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.85))
        bottom.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.3)))
        element("Schule").tap()
        XCTAssert(element("Schule entfernen").waitForExistence(timeout: 10))
        takePicture("ordner-nach-ueberblick")
    }

    func testSettings() throws {
        launch()
        app.buttons["Einstellungen"].firstMatch.tap()
        XCTAssert(element("Offline-Speicher").waitForExistence(timeout: 10))
        takePicture("einstellungen")
        element("Datenschutz").tap()
        XCTAssert(element("Was die App sendet").waitForExistence(timeout: 10))
        takePicture("datenschutz")
    }

    func testDarkMode() throws {
        look = "dark"
        launch(arguments: ["-dark"])
        lookAround()
        app.terminate()
        launch(demo: false, tour: true, arguments: ["-dark"])
        app.buttons["Weiter"].tap()
        XCTAssert(element("Schnell finden").waitForExistence(timeout: 10))
        takePicture("tour-2")
    }

    func testLargeType() throws {
        look = "large"
        launch(arguments: largeType)
        lookAround()
    }

    func testEnglish() throws {
        look = "english"
        launch(language: "en")
        lookAround(ticket: "Your ticket to Lindau", invoice: "Your invoice", overview: "Mails per month")
    }

    func testOtherLanguagesGetEnglish() throws {
        launch(language: "fr")
        XCTAssert(element("Your ticket to Lindau").waitForExistence(timeout: 20))
        XCTAssert(element("Dates").exists)
    }

    // MARK: Helpers

    private let largeType = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]

    private func launch(demo: Bool = true, tour: Bool = false, language: String = "de", arguments: [String] = []) {
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "de" ? "de_DE" : "en_GB",
                               "-fakeLanguageModel", "-hasSeenTour", tour ? "NO" : "YES"] + (demo ? ["-demo"] : []) + arguments
        app.launch()
    }

    private func lookAround(ticket: String = "Ihre Fahrkarte nach Lindau", invoice: String = "Ihre Rechnung",
                            overview: String = "Mails pro Monat") {
        XCTAssert(element(ticket).waitForExistence(timeout: 20))
        takePicture("start")
        element(invoice).tap()
        XCTAssert(app.webViews.staticTexts[invoice].waitForExistence(timeout: 20))
        takePicture("mail-html")
        if !isPad { app.navigationBars.buttons.element(boundBy: 0).tap() }
        openOverview()
        XCTAssert(element(overview).waitForExistence(timeout: 20))
        takePicture("ueberblick")
    }

    private func showTour() {
        for page in 1...10 {
            takePicture("tour-\(page)")
            if app.buttons["Los geht’s"].exists { return }
            app.buttons["Weiter"].tap()
        }
        XCTFail("The tour has no last page")
    }

    private func openOverview() {
        let label = look == "english" ? "Overview" : "Überblick"
        let tab = isPad ? element(label) : app.tabBars.buttons[label]
        XCTAssert(tab.waitForExistence(timeout: 20))
        tab.tap()
    }

    /// The number in the title "12 Treffer". How many there are depends on the date.
    private func hits() -> Int {
        let title = element(" Treffer")
        XCTAssert(title.waitForExistence(timeout: 10))
        return Int(title.label.prefix { $0.isNumber }) ?? 0
    }

    /// The first element whose label contains the text, whatever kind it is.
    private func element(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func takePicture(_ name: String) {
        // Lets transitions and web views finish, so that pictures of the same state look the same.
        Thread.sleep(forTimeInterval: 1.5)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "\(isPad ? "ipad" : "iphone")-\(look)-\(name)"
        picture.lifetime = .keepAlways
        add(picture)
    }
}
