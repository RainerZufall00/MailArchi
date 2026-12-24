import XCTest

/// Takes the pictures for the App Store and the README, light and dark, in the language of the simulator.
/// tools/store/render.js puts headlines above them. Only runs with `ci_scripts/ui_tests.sh store`.
final class StoreTests: DemoTestCase {
    private enum Display: String {
        case iphone, ipad
        case duoOuter = "duo-outer", duoInner = "duo-inner"
        var hasColumns: Bool { self == .ipad || self == .duoInner }
    }

    private let isGerman = Locale.preferredLanguages.first?.hasPrefix("de") == true
    private var display = Display.iphone

    override var hasColumns: Bool { display.hasColumns }
    override var device: String { display.rawValue }

    private var displays: [Display] {
        if ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.contains("Duo") == true { return [.duoOuter, .duoInner] }
        return [isPad ? .ipad : .iphone]
    }

    func testReading() throws {
        try inEveryLook {
            XCTAssert(element(text("Ihre Fahrkarte nach Lindau", "Your ticket to Lindau")).waitForExistence(timeout: 20))
            takePicture("start")
            openInvoice()
            takePicture("mail")
        }
    }

    func testSearching() throws {
        try inEveryLook {
            openSearch(text("Alte Mails durchsuchen", "Search old mails"))
            app.searchFields.firstMatch.typeText(text("Rechnung von Hellstrom letztes Jahr", "Invoice from Hellstrom last year"))
            let suggestion = element(text("Als Satz verstehen", "Understand as a sentence"))
            XCTAssert(suggestion.waitForExistence(timeout: 10))
            takePicture("sentence")
            suggestion.tap()
            XCTAssert(element(text("hellstrom entfernen", "Remove hellstrom")).waitForExistence(timeout: 10))
            if hasColumns { openInvoice() }
            takePicture("results")
        }
    }

    func testFolders() throws {
        try inEveryLook {
            // Next to the list, they are always in sight.
            if hasColumns { return }
            app.tabBars.buttons[text("Ordner", "Folders")].tap()
            XCTAssert(element(text("Familie", "Family")).waitForExistence(timeout: 20))
            unfold(text("Rechnungen", "Invoices"))
            XCTAssert(element(text("Strom", "Electricity")).waitForExistence(timeout: 10))
            takePicture("folders")
        }
    }

    func testOverview() throws {
        try inEveryLook {
            openOverview(text("Überblick", "Overview"))
            XCTAssert(element(text("Häufigste Absender", "Top senders")).waitForExistence(timeout: 20))
            takePicture("overview")
        }
    }

    // MARK: Helpers

    private func text(_ german: String, _ english: String) -> String { isGerman ? german : english }

    private func inEveryLook(_ walk: () throws -> Void) throws {
        for display in displays {
            self.display = display
            if display == .duoOuter || display == .duoInner { try turnHinge(to: display == .duoInner ? .pi : 0) }
            for isDark in [false, true] {
                look = "\(isGerman ? "de" : "en")-\(isDark ? "dark" : "light")"
                launch(language: isGerman ? "de" : "en", arguments: isDark ? ["-dark"] : [])
                try walk()
                app.terminate()
            }
        }
    }

    /// `XCUIDevice.shared.hinge?.angle = angle`. Xcode 27.3 is the first to know the hinge, and the other tests still
    /// build with an older one.
    private func turnHinge(to angle: Double) throws {
        let device = XCUIDevice.shared
        try XCTSkipUnless(device.responds(to: Selector(("hinge"))), "Needs Xcode 27.3")
        let hinge = try XCTUnwrap(device.value(forKey: "hinge") as? NSObject, "This simulator has no hinge")
        hinge.setValue(angle, forKey: "angle")
        Thread.sleep(forTimeInterval: 3)
    }

    private func openInvoice() {
        let subject = text("Ihre Rechnung", "Your invoice")
        element(subject).tap()
        XCTAssert(app.webViews.staticTexts[subject].waitForExistence(timeout: 20))
    }
}
