// SPDX-License-Identifier: Apache-2.0
import XCTest
import Vision
import ImageIO

// Runs on the disposable hosted iPhone Simulator only. The separate fixture
// provider is the sole external source. No coordinate guesses, no OS trust
// changes, no user-owned audio, and no production app modifications.
final class AppleNativePickerProbe: XCTestCase {
    private let title = "ocf-native-picker-acceptance.wav"
    private let id = "org.ocfproject.ocfPreview"

    private func accessible(_ app: XCUIApplication, _ label: String) -> XCUIElement? {
        let query = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ OR identifier == %@ OR label BEGINSWITH %@", label, label, label + ", "))
        let candidates = query.allElementsBoundByIndex.filter { $0.exists && $0.isHittable }
        let controls = candidates.filter { [.button, .cell, .link, .switch, .tabBar].contains($0.elementType) }
        if controls.count == 1 { return controls[0] }
        if controls.isEmpty && candidates.count == 1 { return candidates[0] }
        return nil
    }

    private func recognized(_ app: XCUIApplication) throws -> [VNRecognizedText] {
        // Only the disposable fixture app's own screen. No screenshot bytes
        // or arbitrary recognized text are saved/logged/uploaded.
        let png = app.screenshot().pngRepresentation
        let provider = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData, nil))
        let cg = try XCTUnwrap(CGImageSourceCreateImageAtIndex(provider, 0, nil))
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false
        request.usesCPUOnly = true
        request.minimumTextHeight = 0.008
        try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first }
    }

    private func renderedBoxes(_ label: String, in lines: [VNRecognizedText]) -> [CGRect] {
        let expression = try! NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}])" +
                                                  NSRegularExpression.escapedPattern(for: label) +
                                                  "(?![\\p{L}\\p{N}])")
        return lines.flatMap { line -> [CGRect] in
            let full = NSRange(line.string.startIndex..<line.string.endIndex, in: line.string)
            return expression.matches(in: line.string, range: full).compactMap { match in
                guard let range = Range(match.range, in: line.string),
                      let box = try? line.boundingBox(for: range) else { return nil }
                return box.boundingBox
            }
        }
    }

    private func witness(_ app: XCUIApplication, _ label: String, timeout: TimeInterval = 20) throws {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if accessible(app,label) != nil { return }
            if !renderedBoxes(label,in: try recognized(app)).isEmpty { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        let known = ["Library","Quick Play","Listen","Create","Settings","Welcome to OCF Preview","Take quick tour","Browse official recordings","Add WAV, FLAC, or MP3","Signal bed","Record a spoken clip"]
        let observed = try recognized(app)
        print("OCF_IOS_RENDER_KNOWN",known.filter { !renderedBoxes($0,in:observed).isEmpty })
        XCTFail("Required known rendered label not found: \(label)")
        throw NSError(domain: "OCFAppleUI", code: 1)
    }

    private func tap(_ app: XCUIApplication, _ label: String) throws {
        let deadline = Date().addingTimeInterval(20)
        repeat {
            if let element = accessible(app,label) { element.tap(); return }
            let boxes = renderedBoxes(label,in:try recognized(app))
            if boxes.count == 1, let box=boxes.first {
                // Coordinate is calculated from this exact unique rendered
                // label, never guessed from a template screen or neighboring
                // controls. Every action is followed by its real next screen.
                app.coordinate(withNormalizedOffset:CGVector(dx:box.midX,dy:1-box.midY)).tap()
                print("OCF_IOS_RENDERED_TOUCH",label)
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        let known = ["Library","Quick Play","Listen","Create","Settings","Welcome to OCF Preview","Take quick tour","Browse official recordings","Add WAV, FLAC, or MP3","Signal bed","Record a spoken clip"]
        let observed=try recognized(app)
        print("OCF_IOS_RENDER_KNOWN",known.filter { !renderedBoxes($0,in:observed).isEmpty })
        XCTFail("No unique accessible or rendered exact control for \(label)")
        throw NSError(domain: "OCFAppleUI",code:2)
    }

    private func presentLibrary(_ app: XCUIApplication) throws {
        if app.staticTexts["Welcome to OCF Preview"].exists {
            // Exact public controls only. The quick tour can be dismissed.
            for label in ["Close", "Skip", "Done"] where app.buttons[label].isHittable {
                app.buttons[label].tap()
                break
            }
        }
        try tap(app, "Library")
        try witness(app, "Add WAV, FLAC, or MP3")
    }

    private func openPicker(_ app: XCUIApplication) throws {
        try tap(app, "Add WAV, FLAC, or MP3")
        try witness(app, "What kind of audio is this?")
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
        try witness(app, "Add WAV, FLAC, or MP3")
        XCTAssertFalse(app.staticTexts[title].exists)
        print("OCF_IOS_FILES_CANCEL_PASS")
        try openPicker(app)
        // Files can start on Recents or Browse; navigate its exact locations.
        let browse = app.buttons["Browse"]
        if browse.waitForExistence(timeout: 5) && browse.isHittable { browse.tap() }
        if accessible(app,"On My iPhone") == nil, browse.isHittable { browse.tap() }
        try tap(app, "On My iPhone")
        try tap(app, "OCF QA Fixture")
        try tap(app, title)
        try witness(app, title, timeout: 35)
        try witness(app, "Signal bed")
        print("OCF_IOS_FILES_IMPORT_PASS")
    }

    func testColdRetainedAndPlayingAfterExternalSourceRemoved() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: id)
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        try presentLibrary(app)
        try witness(app, title)
        try witness(app, "Signal bed")
        print("OCF_IOS_COLD_LIBRARY_PASS")
        try tap(app, title)
        try witness(app, "Local playback")
        // Use a distinct semantic Play action, not the main navigation tab.
        try tap(app,"Play")
        try witness(app, "Playing")
        let clock = try NSRegularExpression(pattern: "(?<![0-9])0:([0-5][0-9])(?![0-9])")
        var seen: [Int] = []
        let deadline = Date().addingTimeInterval(14)
        while Date() < deadline {
            let texts = app.staticTexts.allElementsBoundByIndex.map(\.label) + (try recognized(app)).map(\.string)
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
        try witness(app, "Microphone permission was not granted. Playback is still available.")
        XCTAssertFalse(app.staticTexts["Recording microphone"].exists)
        print("OCF_IOS_EXPLICIT_MIC_DENIAL_PASS")
    }
}
