import XCTest
import AppKit

// Synthetic stock Flutter control only. No OCF product, user data, media,
// picker, or real device is accessed by this diagnostic.
final class StockFlutterAXControl: XCTestCase {
    func testRenderedStockControlAndAccessibility() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }
        XCTAssertEqual(app.state, .runningForeground)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 25))
        print("OCF_STOCK_NATIVE_WINDOW frame=\(window.frame)")
        // The synthetic Dart UI has an exact blue background. Sample only the
        // owned control window; no screenshot is exported or retained here.
        var fraction = 0.0
        let deadline = Date().addingTimeInterval(20)
        repeat {
            if let image = NSBitmapImageRep(data: window.screenshot().pngRepresentation) {
                let w = image.pixelsWide, h = image.pixelsHigh
                var blue = 0, total = 0
                if w > 16 && h > 16 {
                    for y in stride(from: h / 8, to: h * 7 / 8, by: max(1, h / 32)) {
                        for x in stride(from: w / 8, to: w * 7 / 8, by: max(1, w / 32)) {
                            if let c = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) {
                                total += 1
                                if abs(c.redComponent - 19.0 / 255) < 0.12 && abs(c.greenComponent - 101.0 / 255) < 0.12 && abs(c.blueComponent - 186.0 / 255) < 0.12 { blue += 1 }
                            }
                        }
                    }
                }
                fraction = total > 0 ? Double(blue) / Double(total) : 0
            }
            if fraction > 0.5 { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        } while Date() < deadline
        print("OCF_STOCK_RENDER BlueFraction=\(fraction)")
        XCTAssertGreaterThan(fraction, 0.5, "Owned control screenshot did not establish the first visible Flutter frame; AX result would be inconclusive.")
        let query = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR identifier == %@", "OCF Stock AX Button", "OCF Stock AX Button"))
        func waitForStockAX(_ timeout: TimeInterval) -> XCUIElement? {
            let axDeadline = Date().addingTimeInterval(timeout)
            repeat {
                if let match = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isEnabled && $0.isHittable }) { return match }
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            } while Date() < axDeadline
            return nil
        }
        func waitForVoiceOverState(_ expected: Bool) -> Bool {
            let until = Date().addingTimeInterval(10)
            repeat {
                if NSWorkspace.shared.isVoiceOverEnabled == expected { return true }
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            } while Date() < until
            return NSWorkspace.shared.isVoiceOverEnabled == expected
        }
        let initialVoiceOver = NSWorkspace.shared.isVoiceOverEnabled
        var match = waitForStockAX(8)
        print("OCF_STOCK_AX_BEFORE voiceOver=\(initialVoiceOver) candidates=\(query.count) enabledHittable=\(match != nil)")
        // Only in this disposable stock macOS runner, request the documented
        // Command-F5 accessibility shortcut. No private notification, trust,
        // preferences, application behavior, or system permission is patched.
        // Restore the starting VoiceOver state if this test actually changes it.
        defer {
            if NSWorkspace.shared.isVoiceOverEnabled != initialVoiceOver {
                app.activate()
                app.typeKey(XCUIKeyboardKey.F5.rawValue, modifierFlags: [.command])
                print("OCF_STOCK_VOICEOVER_RESTORE verified=\(waitForVoiceOverState(initialVoiceOver))")
            }
        }
        if match == nil && !initialVoiceOver {
            app.typeKey(XCUIKeyboardKey.F5.rawValue, modifierFlags: [.command])
            let enabled = waitForVoiceOverState(true)
            print("OCF_STOCK_VOICEOVER_ENABLE verified=\(enabled)")
            XCTAssertTrue(enabled, "Normal VoiceOver shortcut did not activate the system service; do not infer Flutter AX behavior or bypass the host prompt.")
            app.activate()
            match = waitForStockAX(25)
        }
        print("OCF_STOCK_AX_RENDERED voiceOver=\(NSWorkspace.shared.isVoiceOverEnabled) candidates=\(query.count) enabledHittable=\(match != nil)")
        if match == nil { print("OCF_STOCK_AX_HIERARCHY_BEGIN\n\(String(app.debugDescription.prefix(16000)))\nOCF_STOCK_AX_HIERARCHY_END") }
        let button = try XCTUnwrap(match, "Visible stock Flutter control has no enabled/hittable AX candidate on this runner.")
        button.click()
        let clicked = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR identifier == %@", "OCF Stock AX Clicked", "OCF Stock AX Clicked")).firstMatch
        XCTAssertTrue(clicked.waitForExistence(timeout: 10))
        print("OCF_STOCK_AX_CLICK_PASS")
    }
}
