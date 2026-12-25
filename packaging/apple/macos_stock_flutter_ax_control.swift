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
        let axDeadline = Date().addingTimeInterval(25)
        var match: XCUIElement?
        repeat {
            match = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isEnabled && $0.isHittable })
            if match != nil { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < axDeadline
        print("OCF_STOCK_AX_RENDERED candidates=\(query.count) enabledHittable=\(match != nil)")
        if match == nil { print("OCF_STOCK_AX_HIERARCHY_BEGIN\n\(String(app.debugDescription.prefix(16000)))\nOCF_STOCK_AX_HIERARCHY_END") }
        let button = try XCTUnwrap(match, "Visible stock Flutter control has no enabled/hittable AX candidate on this runner.")
        button.click()
        let clicked = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR identifier == %@", "OCF Stock AX Clicked", "OCF Stock AX Clicked")).firstMatch
        XCTAssertTrue(clicked.waitForExistence(timeout: 10))
        print("OCF_STOCK_AX_CLICK_PASS")
    }
}
