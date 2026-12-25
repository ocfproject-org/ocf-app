// SPDX-License-Identifier: Apache-2.0
import XCTest

// Runs on the disposable hosted iPhone Simulator only. The separate fixture
// provider is the sole external source. No coordinate guesses, no OS trust
// changes, no user-owned audio, and no production app modifications.
final class AppleNativePickerProbe: XCTestCase {
    private let title = "ocf-native-picker-acceptance.wav"
    private let id = "org.ocfproject.ocfPreview"

    private func visible(_ app: XCUIApplication, _ label: String, timeout: TimeInterval = 20) throws -> XCUIElement {
        let deadline = Date().addingTimeInterval(timeout)
        let query = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ OR identifier == %@", label, label))
        repeat {
            let candidates = query.allElementsBoundByIndex.filter { $0.exists && $0.isHittable }
            // Flutter may expose one semantic container and its corresponding
            // label. Prefer actual controls in preference to a static label.
            let controls = candidates.filter { [.button, .cell, .link, .switch, .tabBar].contains($0.elementType) }
            if controls.count == 1 { return controls[0] }
            if controls.isEmpty && candidates.count == 1 { return candidates[0] }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        XCTFail("No unique visible exact control for \(label)")
        throw NSError(domain: "OCFAppleUI", code: 1)
    }

    private func tap(_ app: XCUIApplication, _ label: String) throws { try visible(app, label).tap() }

    private func presentLibrary(_ app: XCUIApplication) throws {
        if app.staticTexts["Welcome to OCF Preview"].exists {
            // Exact public controls only. The quick tour can be dismissed.
            for label in ["Close", "Skip", "Done"] where app.buttons[label].isHittable {
                app.buttons[label].tap()
                break
            }
        }
        try tap(app, "Library")
        _ = try visible(app, "Add WAV, FLAC, or MP3")
    }

    private func openPicker(_ app: XCUIApplication) throws {
        try tap(app, "Add WAV, FLAC, or MP3")
        _ = try visible(app, "What kind of audio is this?")
        try tap(app, "Signal bed")
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 20), "Native Files picker Cancel missing")
    }

    func testManagedPickerCancelThenImport() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: id)
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        try presentLibrary(app)
        try openPicker(app)
        app.buttons["Cancel"].tap()
        _ = try visible(app, "Add WAV, FLAC, or MP3")
        XCTAssertFalse(app.staticTexts[title].exists)
        print("OCF_IOS_FILES_CANCEL_PASS")
        try openPicker(app)
        // Files can start on Recents or Browse; navigate its exact locations.
        let browse = app.buttons["Browse"]
        if browse.waitForExistence(timeout: 5) && browse.isHittable { browse.tap() }
        let onDevice = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", "On My iPhone")).firstMatch
        if !onDevice.waitForExistence(timeout: 8), browse.isHittable { browse.tap() }
        try tap(app, "On My iPhone")
        try tap(app, "OCF QA Fixture")
        try tap(app, title)
        _ = try visible(app, title, timeout: 35)
        _ = try visible(app, "Signal bed")
        print("OCF_IOS_FILES_IMPORT_PASS")
    }

    func testColdRetainedAndPlayingAfterExternalSourceRemoved() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: id)
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        try presentLibrary(app)
        _ = try visible(app, title)
        _ = try visible(app, "Signal bed")
        print("OCF_IOS_COLD_LIBRARY_PASS")
        try tap(app, title)
        _ = try visible(app, "Local playback")
        // Use a distinct semantic Play action, not the main navigation tab.
        let play = app.buttons.matching(NSPredicate(format: "label == %@", "Play")).allElementsBoundByIndex
            .filter { $0.isHittable && $0.isEnabled }
        XCTAssertEqual(play.count, 1, "Require exactly one actionable Play control")
        play.first!.tap()
        _ = try visible(app, "Playing")
        let clock = try NSRegularExpression(pattern: "(?<![0-9])0:([0-5][0-9])(?![0-9])")
        var seen: [Int] = []
        let deadline = Date().addingTimeInterval(14)
        while Date() < deadline {
            let texts = app.staticTexts.allElementsBoundByIndex.map(\.label)
            let times = texts.flatMap { text -> [Int] in
                let value = text as NSString
                return clock.matches(in: text, range: NSRange(location: 0, length: value.length)).compactMap {
                    Int(value.substring(with: $0.range(at: 1)))
                }
            }.filter { $0 > 0 && $0 < 24 }
            if let elapsed = times.min(), seen.last.map({ elapsed > $0 }) ?? true { seen.append(elapsed) }
            if let first = seen.first, let last = seen.last, last >= first + 2 {
                print("OCF_IOS_COLD_NATIVE_CLOCK_PASS elapsed=\(first)->\(last)")
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        XCTFail("No advancing elapsed UI clock witnessed")
    }

    func testExplicitMicrophoneDenialKeepsPlaybackAvailable() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: id)
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        try presentLibrary(app)
        try tap(app, "Record a spoken clip")
        try tap(app, "Record")
        // The shell may pre-deny the simulated permission. If an actual
        // prompt occurs, decline, never grant or capture the host microphone.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deny = springboard.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", "Don’t Allow", "Don't Allow")).firstMatch
        if deny.waitForExistence(timeout: 5) && deny.isHittable { deny.tap() }
        _ = try visible(app, "Microphone permission was not granted. Playback is still available.")
        XCTAssertFalse(app.staticTexts["Recording microphone"].exists)
        print("OCF_IOS_EXPLICIT_MIC_DENIAL_PASS")
    }
}
