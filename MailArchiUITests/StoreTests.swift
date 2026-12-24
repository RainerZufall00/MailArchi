import XCTest

/// Takes the pictures for the App Store and the README, in the language of the simulator. tools/store/render.js puts
/// headlines above them. Only runs with `ci_scripts/ui_tests.sh store`.
final class StoreTests: DemoTestCase {
    private let isGerman = Locale.preferredLanguages.first?.hasPrefix("de") == true

    private func text(_ german: String, _ english: String) -> String { isGerman ? german : english }

    override func setUp() async throws {
        try await super.setUp()
        look = isGerman ? "de" : "en"
    }

    func testReading() throws {
        launch(language: look)
        XCTAssert(element(text("Ihre Fahrkarte nach Lindau", "Your ticket to Lindau")).waitForExistence(timeout: 20))
        takePicture("start")
        openInvoice()
        takePicture("mail")
    }

    func testDark() throws {
        launch(language: look, arguments: ["-dark"])
        XCTAssert(element(text("Ihre Rechnung", "Your invoice")).waitForExistence(timeout: 20))
        if isPad { openInvoice() }
        takePicture("dark")
    }

    func testSearching() throws {
        launch(language: look)
        openSearch(text("Alte Mails durchsuchen", "Search old mails"))
        app.searchFields.firstMatch.typeText(text("Rechnung von Hellstrom letztes Jahr", "Invoice from Hellstrom last year"))
        let suggestion = element(text("Als Satz verstehen", "Understand as a sentence"))
        XCTAssert(suggestion.waitForExistence(timeout: 10))
        takePicture("sentence")
        suggestion.tap()
        XCTAssert(element(text("hellstrom entfernen", "Remove hellstrom")).waitForExistence(timeout: 10))
        if isPad { openInvoice() }
        takePicture("results")
    }

    func testFolders() throws {
        try XCTSkipIf(isPad, "They are always in sight")
        launch(language: look)
        app.tabBars.buttons[text("Ordner", "Folders")].tap()
        XCTAssert(element(text("Familie", "Family")).waitForExistence(timeout: 20))
        unfold(text("Rechnungen", "Invoices"))
        XCTAssert(element(text("Strom", "Electricity")).waitForExistence(timeout: 10))
        takePicture("folders")
    }

    func testOverview() throws {
        launch(language: look)
        openOverview(text("Überblick", "Overview"))
        XCTAssert(element(text("Häufigste Absender", "Top senders")).waitForExistence(timeout: 20))
        takePicture("overview")
    }

    private func openInvoice() {
        let subject = text("Ihre Rechnung", "Your invoice")
        element(subject).tap()
        XCTAssert(app.webViews.staticTexts[subject].waitForExistence(timeout: 20))
    }
}
