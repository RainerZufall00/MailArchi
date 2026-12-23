import XCTest

final class ScreenshotTests: XCTestCase {
    func testStart() {
        let app = XCUIApplication()
        app.launch()
        XCTAssert(app.staticTexts["MailArchi"].waitForExistence(timeout: 30))
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "start"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
