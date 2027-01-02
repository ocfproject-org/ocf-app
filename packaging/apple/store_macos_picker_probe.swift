// SPDX-License-Identifier: Apache-2.0
import Cocoa
import ImageIO
import Vision
import XCTest

// A separate keyboard-only witness for the stock macOS hosted environment
// where Flutter's accessibility tree is absent. It does not replace the AX
// acceptance gate. No coordinate clicks, OS trust changes, app injection,
// private Flutter semantics API, or production UI modifications are used.
final class ManagedPickerKeyboardProbe: XCTestCase {
    private let source = URL(fileURLWithPath: "/tmp/ocf-native-picker-acceptance.wav")
    private let moved = URL(fileURLWithPath: "/tmp/ocf-native-picker-acceptance.wav.removed")
    private let title = "ocf-native-picker-acceptance.wav"
    private struct Rendered {
        let image: CGImage
        let lines: [(String, CGRect)]
    }
    private enum Zone: Equatable { case rail, content, anywhere }

    private func normalize(_ text: String) -> String {
        text.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined()
    }

    private func recognize(_ image: CGImage) throws -> Rendered {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false
        // Hosted VMs lack the Apple scaler service. Use the public CPU path
        // and explicitly admit small ordinary UI text. Neither changes the
        // app, accessibility policy, or pixels being inspected.
        request.usesCPUOnly = true
        request.minimumTextHeight = 0.008
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let lines = (request.results ?? []).compactMap { observation -> (String, CGRect)? in
            guard let text = observation.topCandidates(1).first else { return nil }
            return (text.string, observation.boundingBox)
        }
        return Rendered(image: image, lines: lines)
    }

    private func render(_ app: XCUIApplication) throws -> Rendered {
        // Only the app's own synthetic disposable window. Do not save, upload
        // or print captured pixels or raw recognized text.
        let png = app.windows.firstMatch.screenshot().pngRepresentation
        let provider = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(provider, 0, nil))
        return try recognize(image)
    }

    private func wordTokens(_ text: String) -> String {
        let clean = text.lowercased().unicodeScalars.map { scalar in
            CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : " "
        }.joined()
        return " " + clean.split(whereSeparator: \.isWhitespace).joined(separator: " ") + " "
    }

    private func hasRenderedWords(_ shot: Rendered, _ label: String) -> Bool {
        // Exact word sequence, including when Vision joins adjacent labels
        // onto one line or splits a label across two. A focus action still
        // requires the unique exact bounding box separately.
        let all = wordTokens(shot.lines.map { $0.0 }.joined(separator: " "))
        return all.contains(wordTokens(label))
    }

    private func calibrateVision() throws {
        // A known local image drawn with ordinary native system font. This
        // independent check says only whether the runner's OCR works; it is
        // never counted as application rendering or interaction evidence.
        let sample = NSImage(size: NSSize(width: 800, height: 280))
        sample.lockFocus()
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 800, height: 280)).fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 24), .foregroundColor: NSColor.black]
        ("Listen" as NSString).draw(at: NSPoint(x: 40, y: 190), withAttributes: attrs)
        let small: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.black]
        ("Browse official recordings" as NSString).draw(at: NSPoint(x: 40, y: 145), withAttributes: small)
        sample.unlockFocus()
        let tiff = try XCTUnwrap(sample.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: tiff))
        let image = try XCTUnwrap(bitmap.cgImage)
        let shot = try recognize(image)
        let listen = hasRenderedWords(shot, "Listen")
        let browse = hasRenderedWords(shot, "Browse official recordings")
        print("OCF_MAC_VISION_CALIBRATION listen=\(listen) browse14pt=\(browse) lineCount=\(shot.lines.count)")
        XCTAssertTrue(listen && browse, "Independent CPU Vision calibration failed; app OCR would be inconclusive")
    }

    private func reportRenderedState(_ shot: Rendered) {
        // Only fixed, public UI label booleans and coarse pixels. No raw
        // recognized content or image bytes are written outside this test.
        let bitmap = NSBitmapImageRep(cgImage: shot.image)
        let w = bitmap.pixelsWide, h = bitmap.pixelsHigh
        var bins: [Int: Int] = [:]
        var count = 0, light = 0, dark = 0
        if w > 16 && h > 16 {
            for y in stride(from: h / 8, to: h * 7 / 8, by: max(1, h / 48)) {
                for x in stride(from: w / 8, to: w * 7 / 8, by: max(1, w / 48)) {
                    guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    count += 1
                    let r = c.redComponent, g = c.greenComponent, b = c.blueComponent
                    let key = Int(r * 15) * 256 + Int(g * 15) * 16 + Int(b * 15)
                    bins[key, default: 0] += 1
                    if abs(r - 247.0/255) < 0.05 && abs(g - 249.0/255) < 0.05 && abs(b - 1) < 0.05 { light += 1 }
                    if abs(r - 5.0/255) < 0.05 && abs(g - 12.0/255) < 0.05 && abs(b - 33.0/255) < 0.05 { dark += 1 }
                }
            }
        }
        let known = ["OCF Preview", "Listen", "Browse official recordings", "Quick Play", "Library", "Create", "Settings", "My Morning", "Take quick tour", "Local playback", "Add WAV, FLAC, MP3 or M4A", "Ambience", "Narration", "Affirmation", "Signal bed", "Complete recording"]
        let matches = known.filter { hasRenderedWords(shot, $0) }
        let dominant = count > 0 ? Double(bins.values.max() ?? 0) / Double(count) : 0
        print("OCF_MAC_RENDER_DIAGNOSTIC size=\(w)x\(h) samples=\(count) colorBins=\(bins.count) dominantFraction=\(dominant) ocfLight=\(light) ocfDark=\(dark) lineCount=\(shot.lines.count) known=\(matches)")
    }

    private func boxes(_ shot: Rendered, _ label: String, zone: Zone) -> [CGRect] {
        let canonical = normalize(label)
        return shot.lines.filter { text, box in
            let matches = normalize(text) == canonical
            switch zone {
            case .rail: return matches && box.midX < 0.20
            case .content: return matches && box.midX >= 0.15
            case .anywhere: return matches
            }
        }.map { $0.1 }
    }

    private func waitRendered(_ app: XCUIApplication, labels: [String], timeout: TimeInterval = 20) throws -> Rendered {
        let deadline = Date().addingTimeInterval(timeout)
        var last: Rendered? = nil
        repeat {
            let shot = try render(app)
            last = shot
            if labels.allSatisfy({ hasRenderedWords(shot, $0) }) { return shot }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        if let last { reportRenderedState(last) }
        XCTFail("Rendered window did not expose required known labels: \(labels)")
        throw NSError(domain: "OCFRenderedControl", code: 1)
    }

    private func tab(_ app: XCUIApplication) {
        app.typeKey(XCUIKeyboardKey.tab.rawValue, modifierFlags: [])
        RunLoop.current.run(until: Date().addingTimeInterval(0.24))
    }

    private func patch(_ shot: Rendered, label: CGRect, zone: Zone) throws -> [UInt8] {
        let w = CGFloat(shot.image.width), h = CGFloat(shot.image.height)
        // OCR locates the label, not a click point. In the rail the ink focus
        // ring is above the label around the icon. A bounded crop measures
        // that actual focus state, and the test sends only Tab/Return.
        let scale = w / 800.0
        let insetX = max(10, 18 * scale)
        // Content choices can be contiguous 36-point dialog rows. A broad
        // vertical padding would count the neighboring row's focus. The
        // actual Flutter route regression proves a tight content crop has
        // no such change before the intended row receives focus.
        let insetY = zone == .rail ? max(8, 12 * scale) : max(2, 3 * scale)
        let upper = zone == .rail ? 36 * scale : insetY
        let candidate = CGRect(x: label.minX * w - insetX,
                               y: (1 - label.maxY) * h - upper,
                               width: label.width * w + 2 * insetX,
                               height: label.height * h + upper + insetY)
        let rect = candidate.integral.intersection(CGRect(x: 0, y: 0, width: w, height: h))
        let crop = try XCTUnwrap(shot.image.cropping(to: rect))
        // Normalize every measured patch into the same 64×32 RGBA geometry.
        let width = 64, height = 32
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let ok = bytes.withUnsafeMutableBytes { memory -> Bool in
            guard let context = CGContext(data: memory.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        XCTAssertTrue(ok)
        return bytes
    }

    private func difference(_ a: [UInt8], _ b: [UInt8]) -> Double {
        precondition(a.count == b.count && a.count == 64 * 32 * 4)
        var changed = 0
        for i in stride(from: 0, to: a.count, by: 4) {
            if (0..<3).contains(where: { abs(Int(a[i + $0]) - Int(b[i + $0])) >= 10 }) { changed += 1 }
        }
        return Double(changed) / Double(a.count / 4)
    }

    private func keyboardActivate(_ app: XCUIApplication, _ label: String, zone: Zone,
                                  maxTabs: Int = 32, competitors: [String] = []) throws {
        // Never select a predicted position. Require a uniquely recognized
        // actual visible label and a stable rendered focus change near it.
        // For a role dialog with contiguous choices, also require that the
        // target's own patch changes more than every other role's patch.
        let labels = [label] + competitors
        var initial: Rendered? = nil
        for _ in 0...maxTabs {
            let shot = try render(app)
            if labels.allSatisfy({ boxes(shot, $0, zone: zone).count == 1 }) { initial = shot; break }
            tab(app)
        }
        let first = try XCTUnwrap(initial, "Unique rendered control missing: \(label)")
        var locations: [String: CGRect] = [:]
        var samples: [String: [[UInt8]]] = [:]
        for name in labels {
            let rect = try XCTUnwrap(boxes(first, name, zone: zone).first)
            locations[name] = rect
            samples[name] = [try patch(first, label: rect, zone: zone)]
        }
        // Among three distinct Tab positions, two unfocused appearances
        // should agree. Choose the closest pair for every role independently.
        for _ in 0..<2 {
            tab(app)
            let shot = try render(app)
            for name in labels {
                let rect = try XCTUnwrap(boxes(shot, name, zone: zone).first, "Target scrolled out during focus baseline: \(name)")
                XCTAssertEqual(boxes(shot, name, zone: zone).count, 1)
                let whereAt = locations[name]!
                XCTAssertLessThan(abs(rect.midX - whereAt.midX) + abs(rect.midY - whereAt.midY), 0.015)
                samples[name]!.append(try patch(shot, label: rect, zone: zone))
            }
        }
        let pairs = [(0,1), (0,2), (1,2)]
        var baselines: [String: [UInt8]] = [:]
        for name in labels {
            let frames = samples[name]!
            let pair = try XCTUnwrap(pairs.min { difference(frames[$0.0], frames[$0.1]) < difference(frames[$1.0], frames[$1.1]) })
            XCTAssertLessThan(difference(frames[pair.0], frames[pair.1]), 0.01, "No stable unfocused rendered baseline for \(name)")
            baselines[name] = frames[pair.0]
        }
        func patches(_ shot: Rendered) throws -> [String: [UInt8]]? {
            var current: [String: [UInt8]] = [:]
            for name in labels {
                guard boxes(shot, name, zone: zone).count == 1,
                      let rect = boxes(shot, name, zone: zone).first else { return nil }
                let whereAt = locations[name]!
                guard abs(rect.midX - whereAt.midX) + abs(rect.midY - whereAt.midY) < 0.015 else { return nil }
                current[name] = try patch(shot, label: rect, zone: zone)
            }
            return current
        }
        func decisive(_ current: [String: [UInt8]]) -> (Bool, Double, Double) {
            let delta = difference(baselines[label]!, current[label]!)
            let rival = competitors.map { difference(baselines[$0]!, current[$0]!) }.max() ?? 0
            return (delta >= 0.025 && (competitors.isEmpty || (delta >= 0.15 && delta >= rival + 0.10)), delta, rival)
        }
        for _ in 0...maxTabs {
            if let current = try patches(render(app)) {
                let (focused, delta, rival) = decisive(current)
                if focused {
                    // Require that the observed change has settled, not a
                    // transition animation. Exact expected destination is
                    // asserted by the caller after ordinary Return.
                    RunLoop.current.run(until: Date().addingTimeInterval(0.15))
                    if let proof = try patches(render(app)), decisive(proof).0,
                       labels.allSatisfy({ difference(current[$0]!, proof[$0]!) < 0.01 }) {
                        print("OCF_MAC_KEYBOARD_FOCUS_PASS label=\(label) changed=\(delta) rival=\(rival)")
                        app.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
                        return
                    }
                }
            }
            tab(app)
        }
        XCTFail("No decisive visible keyboard focus witness for \(label)")
        throw NSError(domain: "OCFRenderedControl", code: 2)
    }

    private func revealWithTabs(_ app: XCUIApplication, label: String, screen: String) throws {
        // The stored source selector is below the initial compact-window
        // fold. Traverse normal focus order without activating controls and
        // require the actual selected source text to become visible.
        for _ in 0...32 {
            let shot = try render(app)
            if hasRenderedWords(shot, screen) && hasRenderedWords(shot, label) { return }
            tab(app)
        }
        reportRenderedState(try render(app))
        XCTFail("Stored source could not be revealed by keyboard: \(label)")
        throw NSError(domain: "OCFRenderedControl", code: 3)
    }

    private func library(_ app: XCUIApplication) throws {
        _ = try waitRendered(app, labels: ["Listen", "Browse official recordings"])
        try keyboardActivate(app, "Library", zone: .rail)
        _ = try waitRendered(app, labels: ["Add WAV, FLAC, MP3 or M4A", "Open audio to trim"])
        print("OCF_MAC_KEYBOARD_LIBRARY_PASS")
    }

    private func openPicker(_ app: XCUIApplication) throws -> XCUIElement {
        try keyboardActivate(app, "Add WAV, FLAC, MP3 or M4A", zone: .content)
        let otherRoles = ["Ambience", "Narration", "Affirmation", "Complete recording"]
        _ = try waitRendered(app, labels: ["What kind of audio is this?", "Signal bed"] + otherRoles)
        try keyboardActivate(app, "Signal bed", zone: .content, competitors: otherRoles)
        // This is the ordinary operating system Open sheet, not an OCR
        // substitute for an absent native system accessibility control.
        let sheet = app.windows.firstMatch.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 15), "Native Open sheet missing")
        XCTAssertTrue(sheet.buttons["Cancel"].isEnabled && sheet.buttons["Cancel"].isHittable)
        XCTAssertTrue(sheet.buttons["Open"].exists)
        return sheet
    }

    private func playCold(_ app: XCUIApplication) throws {
        // The compact Library also has four action buttons. The previous
        // host proved the retained row but nearby focus incorrectly opened
        // the Add Audio prompt. Require the same competing-control witness
        // that already distinguished all actual native role selections.
        let libraryActions = ["Add WAV, FLAC, MP3 or M4A", "Open audio to trim", "Add synthetic stereo reference", "Official OCF audio"]
        _ = try waitRendered(app, labels: [title] + libraryActions)
        try keyboardActivate(app, title, zone: .content, competitors: libraryActions)
        _ = try waitRendered(app, labels: ["Local playback"])
        try revealWithTabs(app, label: title, screen: "Local playback")
        print("OCF_MAC_KEYBOARD_COLD_SOURCE_SELECTED_PASS")
        try keyboardActivate(app, "Play", zone: .content)
        _ = try waitRendered(app, labels: ["Now playing", "Playing", title])
        let deadline = Date().addingTimeInterval(14)
        let clock = try NSRegularExpression(pattern: "(?<![0-9])0:([0-5][0-9])(?![0-9])")
        var observed: [Int] = []
        while Date() < deadline {
            let shot = try render(app)
            if hasRenderedWords(shot, "Playing") && hasRenderedWords(shot, title) {
                let times = shot.lines.flatMap { line -> [Int] in
                    let text = line.0 as NSString
                    return clock.matches(in: line.0, range: NSRange(location: 0, length: text.length)).compactMap {
                        Int(text.substring(with: $0.range(at: 1)))
                    }
                }.filter { $0 > 0 && $0 < 24 }
                if let elapsed = times.min(), observed.last.map({ elapsed > $0 }) ?? true { observed.append(elapsed) }
                if let first = observed.first, let last = observed.last, last >= first + 2 {
                    print("OCF_MAC_KEYBOARD_COLD_PLAY_PASS elapsed=\(first)->\(last)")
                    return
                }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTFail("Cold local playback never showed a progressing native-backed clock")
    }

    func testManagedImportUsingKeyboardAndNativeSheet() throws {
        continueAfterFailure = false
        try calibrateVision()
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: moved.path))
        let original = try Data(contentsOf: source)
        let app = XCUIApplication(bundleIdentifier: "org.ocfproject.ocfPreview")
        app.launch()
        defer { app.terminate() }
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 25))
        try library(app)
        let cancelled = try openPicker(app)
        cancelled.buttons["Cancel"].click()
        let empty = try waitRendered(app, labels: ["Add WAV, FLAC, MP3 or M4A", "Your imported or recorded audio appears here."])
        XCTAssertTrue(boxes(empty, title, zone: .anywhere).isEmpty)
        print("OCF_MAC_KEYBOARD_CANCEL_PASS")
        let selected = try openPicker(app)
        app.typeKey("g", modifierFlags: [.command, .shift])
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Go to Folder text field missing")
        field.typeText(source.path)
        field.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
        let open = selected.buttons["Open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10) && open.isEnabled && open.isHittable)
        open.click()
        _ = try waitRendered(app, labels: [title, "Add WAV, FLAC, MP3 or M4A", "Signal bed"])
        XCTAssertEqual(try Data(contentsOf: source), original)
        print("OCF_MAC_KEYBOARD_IMPORT_PASS")
        // The runner shell owns the external synthetic file. Its normal
        // move between separate XCTest invocations proves source absence
        // without broadening this XCTest/app sandbox permission.
    }

    func testColdRetainedPlaybackAfterSourceMove() throws {
        continueAfterFailure = false
        try calibrateVision()
        let app = XCUIApplication(bundleIdentifier: "org.ocfproject.ocfPreview")
        app.launch()
        defer { app.terminate() }
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 25))
        try library(app)
        _ = try waitRendered(app, labels: [title, "Add WAV, FLAC, MP3 or M4A", "Signal bed"])
        print("OCF_MAC_KEYBOARD_COLD_RETENTION_PASS")
        try playCold(app)
    }
    // Run only in a separate fresh hosted runner after the exact app's mic
    // access is reset. Never grant access or record host input.
    func testDeniedMicrophoneNeverStartsRecording() throws {
        continueAfterFailure = false
        try calibrateVision()
        let app = XCUIApplication(bundleIdentifier: "org.ocfproject.ocfPreview")
        let monitor = addUIInterruptionMonitor(withDescription: "Microphone access") { alert in
            for label in ["Don’t Allow", "Don't Allow", "Deny"] {
                let button = alert.buttons[label]
                if button.exists && button.isHittable { button.click(); return true }
            }
            return false
        }
        defer { removeUIInterruptionMonitor(monitor) }
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 25))
        // The frozen public app exposes recording under Create, not Library.
        // Enter the normal mix setup so its recorder action is above the fold.
        _ = try waitRendered(app, labels: ["Listen", "Browse official recordings"])
        try keyboardActivate(app, "Create", zone: .rail)
        _ = try waitRendered(app, labels: ["Build a custom mix", "Build a session timeline"])
        try keyboardActivate(app, "Build a custom mix", zone: .content)
        _ = try waitRendered(app, labels: ["Add WAV, FLAC, MP3 or M4A", "Record a spoken clip"])
        try keyboardActivate(app, "Record a spoken clip", zone: .content)
        _ = try waitRendered(app, labels: ["Record a spoken clip", "Recordings stay on this device", "Record"])
        try keyboardActivate(app, "Record", zone: .content)
        let deadline = Date().addingTimeInterval(25)
        while Date() < deadline {
            for owner in [app, XCUIApplication(bundleIdentifier: "com.apple.UserNotificationCenter"), XCUIApplication(bundleIdentifier: "com.apple.SecurityAgent")] {
                for label in ["Don’t Allow", "Don't Allow", "Deny"] {
                    let button=owner.buttons[label]
                    if button.exists && button.isHittable { button.click() }
                }
            }
            let shot=try render(app)
            XCTAssertFalse(hasRenderedWords(shot,"Recording microphone"), "Recording must never start in denial proof")
            if hasRenderedWords(shot,"Microphone permission was not granted. Playback is still available.") {
                print("OCF_MAC_EXPLICIT_MIC_DENIAL_PASS")
                return
            }
            RunLoop.current.run(until:Date().addingTimeInterval(0.25))
        }
        XCTFail("Native macOS microphone-denial state not observed")
    }

}
