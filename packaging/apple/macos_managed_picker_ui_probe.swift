import XCTest

// Disposable GitHub-hosted test only. The source is a byte-identical copy of
// the app's existing nonmusical stereo-check fixture, outside the sandbox.
final class ManagedPickerNativeProbe: XCTestCase {
    private let source = URL(fileURLWithPath: "/tmp/ocf-native-picker-acceptance.wav")
    private let moved = URL(fileURLWithPath: "/tmp/ocf-native-picker-acceptance.wav.removed")

    // Print bounded diagnostics in the Actions log as well as the XCTest
    // result. The hosted runner is disposable and contains only test data.
    private func diagnose(_ app: XCUIApplication, labels: [String], matches: [XCUIElement]) {
        print("OCF_MAC_AX_FAILURE labels=\(labels) candidateCount=\(matches.count) appState=\(app.state.rawValue)")
        for window in app.windows.allElementsBoundByIndex.prefix(3) {
            print("OCF_MAC_AX_WINDOW frame=\(window.frame) exists=\(window.exists)")
        }
        for candidate in matches.prefix(12) {
            print("OCF_MAC_AX_CANDIDATE type=\(candidate.elementType.rawValue) label=\(candidate.label.prefix(160)) identifier=\(candidate.identifier.prefix(160)) exists=\(candidate.exists) enabled=\(candidate.isEnabled) hittable=\(candidate.isHittable) frame=\(candidate.frame)")
        }
        let description = String(app.debugDescription.prefix(16000))
        print("OCF_MAC_AX_HIERARCHY_BEGIN\n\(description)\nOCF_MAC_AX_HIERARCHY_END")
        let hierarchy = XCTAttachment(string: description)
        hierarchy.name = "Owned runner accessibility hierarchy (bounded)"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }

    private func visible(_ app: XCUIApplication, labels: [String], timeout: TimeInterval = 25, requireAction: Bool = true) -> XCUIElement? {
        let predicate = NSPredicate(format: "label IN %@ OR identifier IN %@", labels, labels)
        let query = app.descendants(matching: .any).matching(predicate)
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if let match = query.allElementsBoundByIndex.first(where: { $0.exists && (!requireAction || ($0.isEnabled && $0.isHittable)) }) {
                return match
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        diagnose(app, labels: labels, matches: query.allElementsBoundByIndex)
        return nil
    }

    private func click(_ app: XCUIApplication, labels: [String], timeout: TimeInterval = 25) throws {
        let match = try XCTUnwrap(visible(app, labels: labels, timeout: timeout), "Missing enabled/hittable control: \(labels)")
        match.click()
    }

    private func library(_ app: XCUIApplication) throws {
        // The desktop shell uses a NavigationRail at ordinary window sizes,
        // not necessarily the mobile four-tab semantics. Prove that the
        // default Play page loaded before looking up its Library destination.
        _ = try XCTUnwrap(visible(app, labels: ["Listen"], requireAction: false), "Default Listen heading was not exposed")
        _ = try XCTUnwrap(visible(app, labels: ["Browse official recordings"]), "Default Play/Browse shell was not ready")
        print("OCF_MAC_MANAGED_PLAY_SHELL_PASS")
        try click(app, labels: ["Library", "Library Tab 2 of 4", "Library\nTab 2 of 4", "Library, Tab 2 of 4"])
        _ = try XCTUnwrap(visible(app, labels: ["Library"], requireAction: false), "Library heading was not exposed")
        _ = try XCTUnwrap(visible(app, labels: ["Open audio to trim"], requireAction: false), "Library page content was not exposed")
        _ = try XCTUnwrap(visible(app, labels: ["Add WAV, FLAC, or MP3"]), "Library import did not become ready")
        print("OCF_MAC_MANAGED_LIBRARY_PASS")
    }

    private func openPicker(_ app: XCUIApplication) throws {
        try click(app, labels: ["Add WAV, FLAC, or MP3"])
        try click(app, labels: ["Signal bed"])
        _ = try XCTUnwrap(visible(app, labels: ["Cancel"]), "Native one-file Open panel did not appear")
    }

    private func imported(_ app: XCUIApplication) -> XCUIElement {
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "ocf-native-picker-acceptance.wav")).firstMatch
    }

    func testManagedImportCancelSelectAndColdRetention() throws {
        continueAfterFailure = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: moved.path))
        let original = try Data(contentsOf: source)
        let app = XCUIApplication(bundleIdentifier: "org.ocfproject.ocfPreview")
        app.launch()
        defer { app.terminate() }
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 25))
        print("OCF_MAC_MANAGED_WINDOW_PASS")
        try library(app)
        try openPicker(app)
        try click(app, labels: ["Cancel"])
        _ = try XCTUnwrap(visible(app, labels: ["Add WAV, FLAC, or MP3"]), "Cancel did not return to Library")
        XCTAssertFalse(imported(app).exists, "Cancel must not import the source")
        print("OCF_MAC_MANAGED_CANCEL_PASS")
        try openPicker(app)
        // Use the normal native Go to Folder shortcut, not direct sandbox file
        // access or synthetic injection into the application.
        app.typeKey("g", modifierFlags: [.command, .shift])
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Go to Folder field was not exposed")
        field.typeText(source.path)
        field.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
        try click(app, labels: ["Open"])
        XCTAssertTrue(imported(app).waitForExistence(timeout: 25), "Managed recording not visible after selecting Open")
        XCTAssertEqual(try Data(contentsOf: source), original)
        print("OCF_MAC_MANAGED_IMPORT_PASS")
        // Move only the known synthetic source. The app's managed copy should
        // remain available after the app has released the selection scope.
        try FileManager.default.moveItem(at: source, to: moved)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 25))
        try library(app)
        XCTAssertTrue(imported(app).waitForExistence(timeout: 25), "Managed recording did not survive cold reopen and source move")
        XCTAssertEqual(try Data(contentsOf: moved), original)
        print("OCF_MAC_MANAGED_COLD_RETENTION_PASS")
    }
}
