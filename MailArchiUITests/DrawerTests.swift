import XCTest

/// Temporary: finds out why a tap next to the mailboxes doesn't close them.
final class DrawerTests: DemoTestCase {
    func testButton0() throws { try check(0, bySwipe: false) }
    func testSwipe0() throws { try check(0, bySwipe: true) }
    func testButton2() throws { try check(2, bySwipe: false) }
    func testSwipe2() throws { try check(2, bySwipe: true) }
    func testSwipe3() throws { try check(3, bySwipe: true) }
    func testSwipe4() throws { try check(4, bySwipe: true) }
    func testSwipe5() throws { try check(5, bySwipe: true) }

    private func check(_ variant: Int, bySwipe: Bool) throws {
        try XCTSkipIf(isPad)
        continueAfterFailure = true
        launch(arguments: ["-drawer", "\(variant)"])
        XCTAssert(element("Mails pro Monat").waitForExistence(timeout: 20))
        openMainScreen("Neueste Mails")
        XCTAssert(element("Ihre Fahrkarte nach Lindau").waitForExistence(timeout: 20))
        let folder = element("Familie")
        var report = "variant \(variant), swipe \(bySwipe):"
        func open() {
            if folder.exists { return }
            if bySwipe { element("Ihre Rechnung").swipeRight() } else { openSidebar() }
            report += folder.waitForExistence(timeout: 5) ? " opened" : " NOT opened"
            Thread.sleep(forTimeInterval: 1)
        }
        for point in [CGVector(dx: 0.96, dy: 0.5), CGVector(dx: 0.9, dy: 0.3), CGVector(dx: 0.9, dy: 0.7)] {
            open()
            app.coordinate(withNormalizedOffset: point).tap()
            report += folder.waitForNonExistence(timeout: 3) ? ", tap closes" : ", tap does NOTHING"
        }
        open()
        let shade = app.buttons["Schließen"]
        report += ", shade exists \(shade.exists) hittable \(shade.exists && shade.isHittable) \(shade.exists ? shade.frame : .zero)"
        app.swipeLeft()
        report += folder.waitForNonExistence(timeout: 3) ? ", swipe closes" : ", swipe does NOTHING"
        XCTFail(report)
    }
}
