import XCTest

final class StandardReleaseUIProbe: XCTestCase {
    func testStandardReleaseWindowAndOfficialBrowse() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "org.ocfproject.ocfPreview")
        app.launch()
        defer { app.terminate() }
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 20))
        print("OCF_MAC_UI_WINDOW_PASS")

        // A fresh runner may show the first-run tour before reaching Play.
        let browse = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Browse official recordings")).firstMatch
        if !browse.waitForExistence(timeout: 10) {
            let dismiss = app.buttons.matching(NSPredicate(
                format: "label IN %@", ["Dismiss", "Skip", "Close", "Not now"]
            )).firstMatch
            if dismiss.exists && dismiss.isHittable { dismiss.click() }
            let play = app.buttons["Play"]
            if play.exists && play.isHittable { play.click() }
        }
        XCTAssertTrue(browse.waitForExistence(timeout: 15), "Official Browse control is not exposed by Release accessibility")
        XCTAssertTrue(browse.isHittable)
        browse.click()
        print("OCF_MAC_UI_BROWSE_ACTIVATED")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "Access to Energy"))
            .firstMatch.waitForExistence(timeout: 15), "Expected official catalog row is not exposed")
        print("OCF_MAC_UI_OFFICIAL_ROW_PASS")
    }
}
