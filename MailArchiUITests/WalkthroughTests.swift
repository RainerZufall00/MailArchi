import XCTest

/// Walks through the demo and takes a picture of every screen.
final class WalkthroughTests: DemoTestCase {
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
        waitForKeyboard()
        address.typeText("http://archiv.example.org\n")
        // The return key moves on to the next field.
        Thread.sleep(forTimeInterval: 1)
        app.secureTextFields.firstMatch.typeText("ma_test\n")
        XCTAssert(element("Diese Adresse braucht HTTPS").waitForExistence(timeout: 10))
        takePicture("verbinden-fehler")

        app.swipeUp()
        element("Zusätzliche Anmeldung vor dem Server").tap()
        XCTAssert(element("Weitere Kopfzeile").waitForExistence(timeout: 10))
        takePicture("verbinden-anmeldung")

        // All of this has moved the button below the edge of the screen.
        app.swipeUp()
        element("Mit Beispielmails ausprobieren").tap()
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 10))
    }

    func testReading() throws {
        launch()
        openNewest()
        takePicture("neueste")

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

    func testMoreLikeThisMail() throws {
        launch()
        openNewest()
        element("Ihre Rechnung").tap()
        XCTAssert(element("Rechnung.pdf").waitForExistence(timeout: 10))
        app.buttons["Mails vom Absender"].tap()
        XCTAssert(element("hellstrom.example entfernen").waitForExistence(timeout: 10))
        XCTAssertGreaterThan(hits(), 1)
        takePicture("mails-vom-absender")
        // On the iPad, the mail has stayed next to the list.
        if !isPad {
            goBack()
            XCTAssert(element("Rechnung.pdf").waitForExistence(timeout: 10))
        }
        app.buttons["Gleicher Betreff"].tap()
        XCTAssert(element("Ihre Rechnung entfernen").waitForExistence(timeout: 10))
        XCTAssertGreaterThan(hits(), 0)
        takePicture("gleicher-betreff")
    }

    func testFindingInMail() throws {
        launch()
        openNewest()
        element("Ihre Rechnung").tap()
        XCTAssert(app.webViews.staticTexts["Ihre Rechnung"].waitForExistence(timeout: 20))
        app.buttons["In der Mail suchen"].tap()
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        skipKeyboardTip()
        app.typeText("Rechnung")
        takePicture("in-mail-suchen")
        app.buttons.matching(NSPredicate(format: "label IN {'Fertig', 'Done', 'Schließen'}")).firstMatch.tap()
        XCTAssert(app.buttons["In der Mail suchen"].waitForExistence(timeout: 10))
        XCTAssert(element("Rechnung.pdf").isHittable, "The mail is back")
    }

    func testExport() throws {
        launch()
        openNewest()
        element("Ihre Rechnung").tap()
        XCTAssert(element("Rechnung.pdf").waitForExistence(timeout: 10))
        app.buttons["Teilen"].firstMatch.tap()
        XCTAssert(app.buttons["Als PDF teilen"].waitForExistence(timeout: 10))
        takePicture("teilen")
        // The dialog shows the pages of the PDF. A slow Mac needs a while to make them.
        let close = app.buttons.matching(NSPredicate(format: "label IN {'Schließen', 'Abbrechen', 'Close', 'Cancel'}")).firstMatch
        for (button, picture) in [("Drucken", "drucken"), ("Als PDF teilen", "pdf-teilen")] {
            if !app.buttons[button].exists { app.buttons["Teilen"].firstMatch.tap() }
            app.buttons[button].tap()
            XCTAssert(close.waitForExistence(timeout: 60))
            Thread.sleep(forTimeInterval: 3)
            takePicture(picture)
            close.tap()
            XCTAssert(close.waitForNonExistence(timeout: 20))
        }
    }

    func testInvoice() throws {
        launch()
        openNewest()
        element("E-Rechnung für Ihr Fahrrad").tap()
        XCTAssert(element("xrechnung.xml").waitForExistence(timeout: 10))
        element("xrechnung.xml").tap()
        _ = element("Beispieldokument").waitForExistence(timeout: 20)
        takePicture("e-rechnung")
    }

    func testOrder() throws {
        launch()
        openNewest()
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
        openNewest()
        element("Feiertage bei uns").tap()
        XCTAssert(element("Braucht ihr noch Stühle").waitForExistence(timeout: 10))
        takePicture("mail-text")
        app.buttons["Vorherige Mail"].tap()
        XCTAssert(element("Wagen 7, Platz 42").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Vorherige Mail"].isEnabled)
    }

    func testSearching() throws {
        launch()
        openSearch("Alte Mails durchsuchen")
        let field = app.searchFields.firstMatch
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

    func testPinnedSearch() throws {
        launch()
        openSearch("Alte Mails durchsuchen")
        app.searchFields.firstMatch.typeText("Rechnung\n")
        XCTAssertGreaterThan(hits(), 0)
        app.buttons["Suche merken"].tap()
        XCTAssert(app.buttons["Suche nicht mehr merken"].waitForExistence(timeout: 10))
        if !isPad {
            takePicture("gemerkt")
            goBack()
            XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 10))
        }
        openSidebar()
        XCTAssert(element("Gemerkte Suchen").waitForExistence(timeout: 10))
        takePicture("gemerkte-suchen")
        app.cells.containing(NSPredicate(format: "label == 'Rechnung'")).firstMatch.tap()
        XCTAssertGreaterThan(hits(), 0)
        XCTAssert(app.buttons["Suche nicht mehr merken"].exists)
    }

    /// The widget opens the app with the same links.
    func testLinks() throws {
        launch()
        openNewest()
        app.open(try XCTUnwrap(URL(string: "mailarchi://search")))
        XCTAssert(element("So findest du mehr").waitForExistence(timeout: 20))
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.open(try XCTUnwrap(URL(string: "mailarchi://overview")))
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
    }

    func testFolders() throws {
        launch()
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        if !isPad {
            XCTAssertFalse(element("Familie").exists, "The mailboxes stay out of the way")
            openSidebar()
        }
        XCTAssert(element("Familie").waitForExistence(timeout: 20))
        takePicture("postfaecher")

        account("Privat", "Ausgeklappt").tap()
        XCTAssert(element("Familie").waitForNonExistence(timeout: 10))
        takePicture("postfaecher-eingeklappt")
        account("Privat", "Eingeklappt").tap()
        XCTAssert(element("Familie").waitForExistence(timeout: 10))

        // A folder with subfolders opens like any other, only its arrow unfolds it.
        element("Rechnungen").tap()
        XCTAssert(element("Rechnungen entfernen").waitForExistence(timeout: 10))
        if !isPad {
            goBack()
            XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 10), "The folder was open on top of the overview")
            openSidebar()
        }
        unfold("Rechnungen")
        XCTAssert(element("Strom").waitForExistence(timeout: 10))
        takePicture("ordner-offen")

        element("Familie").tap()
        XCTAssert(element("Treffen am Wochenende").waitForExistence(timeout: 10))
        takePicture("ordner-familie")
    }

    func testSwipingToMailboxes() throws {
        try XCTSkipIf(isPad, "Has them next to the list")
        launch()
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        let folder = element("Familie")
        app.swipeRight()
        XCTAssert(folder.waitForExistence(timeout: 10))
        app.swipeLeft()
        XCTAssert(folder.waitForNonExistence(timeout: 10))

        // Neither a mail nor the filters get in the way.
        openNewest()
        element("Ihre Rechnung").swipeRight()
        XCTAssert(folder.waitForExistence(timeout: 10))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)).tap()
        XCTAssert(folder.waitForNonExistence(timeout: 10))
        app.buttons["Zeitraum"].swipeLeft()
        app.buttons["Richtung"].swipeRight()
        XCTAssertFalse(folder.waitForExistence(timeout: 3), "The filters come back first")

        // On top of a main screen, the same swipe leads back.
        element("Ihre Rechnung").tap()
        XCTAssert(element("Rechnung.pdf").waitForExistence(timeout: 10))
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssert(element("Rechnung.pdf").waitForNonExistence(timeout: 10))
        XCTAssertFalse(folder.exists)
    }

    func testOverview() throws {
        launch()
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

        if isPad { openMainScreen("Überblick") } else { goBack() }
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mails' AND label CONTAINS 'Empfangen'")).firstMatch.tap()
        XCTAssert(app.navigationBars["Neueste Mails"].waitForExistence(timeout: 10))
    }

    /// The overview has two columns, everything else three. The way back must not end on an empty screen.
    func testOverviewInPortrait() throws {
        try XCTSkipUnless(isPad)
        launch()
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        XCUIDevice.shared.orientation = .portrait
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        takePicture("ueberblick-hochkant")
        element("Mails zeigen").tap()
        let mail = element("Ihre Fahrkarte nach Lindau")
        XCTAssert(mail.waitForExistence(timeout: 10))
        takePicture("treffer-hochkant")
        XCTAssert(mail.isHittable)
    }

    /// A large iPhone has columns when it lies on its side, like an iPhone Duo when it is open.
    func testTurningKeepsThePlace() throws {
        try XCTSkipIf(isPad, "Always has columns")
        launch()
        openNewest()
        let row = element("Ihre Fahrkarte nach Lindau")
        element("Ihre Rechnung").tap()
        let mail = app.webViews.staticTexts["Ihre Rechnung"]
        XCTAssert(mail.waitForExistence(timeout: 20))

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssert(mail.waitForExistence(timeout: 20))
        XCTAssert(row.waitForExistence(timeout: 10), "The list stands next to the mail")
        takePicture("mail-quer")
        app.buttons["Vorherige Mail"].tap()
        XCTAssert(element("Feiertage bei uns?").waitForExistence(timeout: 10))

        XCUIDevice.shared.orientation = .portrait
        XCTAssert(row.waitForNonExistence(timeout: 10), "The mail covers the list")
        XCTAssert(element("Re: Feiertage bei uns?").exists)
        takePicture("mail-nach-drehen")
        goBack()
        XCTAssert(row.waitForExistence(timeout: 10))

        openMainScreen("Überblick")
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        XCTAssert(app.searchFields.firstMatch.waitForExistence(timeout: 10), "The sidebar stands next to it")
        takePicture("ueberblick-quer")
        XCUIDevice.shared.orientation = .portrait
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
    }

    /// Changing the columns builds the sidebar anew. The picture shows whether the tapped folder is still in sight.
    func testSidebarKeepsItsPlace() throws {
        try XCTSkipUnless(isPad)
        look = "large"
        launch(arguments: largeType)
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
        lookAround(overview: "Mails per month", newest: "Newest mails", ticket: "Your ticket to Lindau", invoice: "Your invoice")
    }

    func testOtherLanguagesGetEnglish() throws {
        launch(language: "fr")
        XCTAssert(element("Mails per month").waitForExistence(timeout: 20))
        XCTAssert(element("Received").exists)
    }

    // MARK: Helpers

    private let largeType = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]

    private func openNewest(_ label: String = "Neueste Mails", ticket: String = "Ihre Fahrkarte nach Lindau") {
        openMainScreen(label)
        XCTAssert(element(ticket).waitForExistence(timeout: 20))
    }

    private func lookAround(overview: String = "Mails pro Monat", newest: String = "Neueste Mails",
                            ticket: String = "Ihre Fahrkarte nach Lindau", invoice: String = "Ihre Rechnung") {
        XCTAssert(element(overview).waitForExistence(timeout: 20))
        takePicture("ueberblick")
        openNewest(newest, ticket: ticket)
        takePicture("neueste")
        if !isPad {
            // With large type, the row lies under the search field at first.
            let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            middle.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
        }
        element(invoice).tap()
        XCTAssert(app.webViews.staticTexts[invoice].waitForExistence(timeout: 20))
        takePicture("mail-html")
        // The iPad shows them next to the mail.
        if isPad { return }
        goBack()
        openSidebar()
        takePicture("postfaecher")
    }

    /// The header of an account in the mailboxes. The overview has an entry with the same name.
    private func account(_ name: String, _ state: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ AND value == %@", name, state)).firstMatch
    }

    private func showTour() {
        for page in 1...10 {
            takePicture("tour-\(page)")
            if app.buttons["Los geht’s"].exists { return }
            app.buttons["Weiter"].tap()
        }
        XCTFail("The tour has no last page")
    }

    /// The number in the title "12 Treffer". How many there are depends on the date.
    private func hits() -> Int {
        let title = element(" Treffer")
        XCTAssert(title.waitForExistence(timeout: 10))
        return Int(title.label.prefix { $0.isNumber }) ?? 0
    }
}
