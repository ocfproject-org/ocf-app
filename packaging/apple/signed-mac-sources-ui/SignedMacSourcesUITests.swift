// Proposed independent macOS UI test target only. Never compiled into OCF.app.
// Run only on disposable authorized hosted GUI session, against verified expanded .pkg app.
import XCTest
import Foundation

final class SignedMacSourcesUITests: XCTestCase {
    private let fixture = "OCF signed bookmark fixture"
    // Synthetic syntax only. No actual remote request: never click Browse.
    private let dummy = "https://mega.nz/folder/AAAAAAAA#AAAAAAAAAAAAAAAAAAAAAA"

    private func unique(_ query: XCUIElementQuery, _ label: String) throws -> XCUIElement {
        let match = query.matching(NSPredicate(format: "label == %@", label))
        let item = match.firstMatch
        guard item.waitForExistence(timeout: 30), match.count == 1 else {
            throw NSError(domain: "OCFSignedSourcesUI", code: 1)
        }
        return item
    }
    private func enterSources(_ app: XCUIApplication) throws {
        try unique(app.buttons, "Library").click()
        try unique(app.buttons, "Sources").click()
    }
    func testExactSignedPackageBookmarkColdReopen() throws {
        continueAfterFailure = false
        let path = try XCTUnwrap(ProcessInfo.processInfo.environment["OCF_EXACT_SIGNED_MAC_APP"])
        let url = URL(fileURLWithPath: path, isDirectory: true)
        XCTAssertEqual(url.lastPathComponent, "OCF.app")
        XCTAssertEqual(Bundle(url: url)?.bundleIdentifier, "org.ocfproject.ocf")
        let app = XCUIApplication(url: url)
        defer { if app.state != .notRunning { app.terminate() } }
        XCTAssertEqual(app.state, .notRunning)
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        try enterSources(app)
        XCTAssertTrue(app.staticTexts["No saved sources. Add a folder link to begin."].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts[fixture].exists)
        try unique(app.buttons, "Add sources").click()
        let editors = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Paste folder links"))
        XCTAssertTrue(editors.firstMatch.waitForExistence(timeout: 30))
        let editable = editors.allElementsBoundByIndex.filter { $0.elementType == .textField || $0.elementType == .textView }
        XCTAssertEqual(editable.count, 1)
        let editor = try XCTUnwrap(editable.first)
        editor.click(); editor.typeText(fixture + " " + dummy)
        try unique(app.buttons, "Review links").click()
        try unique(app.buttons, "Save selected sources").click()
        XCTAssertTrue(app.staticTexts[fixture].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["No cached listing"].exists)
        XCTAssertFalse(app.staticTexts["Could not complete the action."].exists)
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 30))
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        try enterSources(app)
        XCTAssertTrue(app.staticTexts[fixture].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["No cached listing"].exists)
        try unique(app.buttons, "Remove").click()
        // After the dialog opens, exactly one Remove control must be within it.
        XCTAssertTrue(app.staticTexts["Remove this saved source? Imported audio is retained."].waitForExistence(timeout: 30))
        let confirmation = app.buttons.matching(NSPredicate(format: "label == %@", "Remove")).allElementsBoundByIndex.filter { $0.isHittable }
        XCTAssertEqual(confirmation.count, 1)
        try XCTUnwrap(confirmation.first).click()
        XCTAssertTrue(app.staticTexts["No saved sources. Add a folder link to begin."].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts[fixture].exists)
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 30))
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        try enterSources(app)
        XCTAssertTrue(app.staticTexts["No saved sources. Add a folder link to begin."].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts[fixture].exists)
        // Only a successful XCTest result is an admissible pass. Never infer
        // a pass from this text alone. No key/item contents or URL are emitted.
        print("OCF_SIGNED_MAC_SOURCES_UI_COLD_REOPEN_PASS")
    }
}
