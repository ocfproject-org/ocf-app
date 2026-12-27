// SPDX-License-Identifier: Apache-2.0
import XCTest

@MainActor
final class TVRemoteTests: XCTestCase {
    private let app = XCUIApplication()
    private let remote = XCUIRemote.shared

    private func waitFocus(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let focused = NSPredicate(format: "exists == true AND hasFocus == true")
        expectation(for: focused, evaluatedWith: element)
        waitForExpectations(timeout: 8)
        XCTAssertTrue(element.hasFocus, file: file, line: line)
    }

    // Native focus after navigation may follow the previous spatial position.
    // Move using the simulated Siri Remote, not a test-only app route or tap.
    private func focusViaRemote(_ target: XCUIElement, preferVertical: Bool = false) {
        XCTAssertTrue(target.waitForExistence(timeout: 8))
        for _ in 0..<12 {
            if target.hasFocus { return }
            let focused = app.buttons.allElementsBoundByIndex.first(where: { $0.hasFocus })
            guard let current = focused else {
                XCTFail("No native Settings focusable button")
                return
            }
            let dx = target.frame.midX - current.frame.midX
            let dy = target.frame.midY - current.frame.midY
            print("OCF native focus route: \(current.identifier) -> \(target.identifier)")
            // Align columns first when the target is far to one side. Then
            // navigate vertically with the remote through the real layout.
            // The catalog header and pager have different horizontal centers.
            // Traverse the intervening card rows first for that real route;
            // horizontal-only alignment otherwise oscillates between the two
            // header arrows, as observed in native attempt 4.
            if preferVertical && abs(dy) > 20 {
                remote.press(dy > 0 ? .down : .up)
                if current.hasFocus && abs(dx) > 20 { remote.press(dx > 0 ? .right : .left) }
            } else if abs(dx) > 110 {
                remote.press(dx > 0 ? .right : .left)
                if current.hasFocus && abs(dy) > 20 { remote.press(dy > 0 ? .down : .up) }
            } else if abs(dy) > 20 {
                remote.press(dy > 0 ? .down : .up)
                if current.hasFocus && abs(dx) > 20 { remote.press(dx > 0 ? .right : .left) }
            } else { remote.press(dx >= 0 ? .right : .left) }
        }
        waitFocus(target)
    }

    private func waitLabel(_ element: XCUIElement, _ label: String) {
        expectation(for: NSPredicate(format: "exists == true AND label == %@", label), evaluatedWith: element)
        waitForExpectations(timeout: 12)
    }

    private func elapsed() -> Int {
        let clock = app.staticTexts["lessonClock"].label.split(separator: " ").first ?? ""
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : -1
    }

    private func waitUntil(_ condition: @escaping () -> Bool, timeout: TimeInterval = 12) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            Thread.sleep(forTimeInterval: 0.15)
        }
        XCTAssertTrue(condition(), "Native UI condition did not become true")
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testRemoteTransportAndSavedSettings() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US"]
        app.launch()
        let open = app.buttons["openLesson"]
        waitFocus(open)
        screenshot("01-library-en-US")
        remote.press(.select)
        let transport = app.buttons["transport"]
        waitFocus(transport)
        waitLabel(app.staticTexts["transportStatus"], "Ready")
        remote.press(.select)
        waitLabel(app.staticTexts["transportStatus"], "Playing")
        waitUntil { self.elapsed() >= 1 }
        screenshot("02-playing-en-US")
        remote.press(.playPause)
        waitLabel(app.staticTexts["transportStatus"], "Paused")
        let paused = elapsed()
        XCTAssertGreaterThanOrEqual(paused, 1)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(elapsed(), paused, "Paused native clock must not advance")
        waitFocus(transport)
        remote.press(.right)
        waitFocus(app.buttons["back10"])
        remote.press(.right)
        waitFocus(app.buttons["forward10"])
        remote.press(.select)
        waitUntil { self.elapsed() >= paused + 9 }
        waitLabel(app.staticTexts["transportStatus"], "Paused")
        let firstSeek = elapsed()
        remote.press(.select)
        waitUntil { self.elapsed() >= firstSeek + 9 }
        waitLabel(app.staticTexts["transportStatus"], "Paused")
        XCTAssertEqual(app.staticTexts["caption"].label, "Notice your natural breathing. There is no need to change its pace.")
        screenshot("03-paused-seek-en-US")
        remote.press(.playPause)
        waitLabel(app.staticTexts["transportStatus"], "Playing")
        let resumed = elapsed()
        waitUntil { self.elapsed() > resumed }
        remote.press(.right)
        waitFocus(app.buttons["stop"])
        remote.press(.select)
        waitLabel(app.staticTexts["transportStatus"], "Stopped")
        XCTAssertEqual(elapsed(), 0)
        remote.press(.menu)
        waitFocus(open)
        // Home row is a real focus route: move through Guide to Settings.
        remote.press(.right)
        waitFocus(app.buttons["openGuide"])
        remote.press(.select)
        waitLabel(app.staticTexts["guideHeading"], "Guide")
        XCTAssertEqual(app.staticTexts["guideSection"].label, "Choose one practice")
        screenshot("04-guide-en-US")
        remote.press(.menu)
        waitFocus(open)
        remote.press(.right)
        waitFocus(app.buttons["openGuide"])
        remote.press(.right)
        waitFocus(app.buttons["openSettings"])
        remote.press(.select)
        let motion = app.buttons["motionToggle"]
        waitLabel(app.staticTexts["settingsHeading"], "Settings")
        screenshot("05-settings-arrival-en-US")
        focusViaRemote(motion)
        let before = motion.label
        remote.press(.select)
        waitUntil { motion.label != before }
        let saved = motion.label
        XCTAssertTrue(saved == "On" || saved == "Off")
        // All three independent gains persist, without touching the disabled
        // timeline channels or relying on test-only preferences injection.
        var levels: [String: String] = [:]
        for lane in ["volume", "rain", "cue"] {
            let plus = app.buttons[lane + "Up"]
            let value = app.staticTexts[lane + "Value"]
            let before = value.label
            focusViaRemote(plus)
            remote.press(.select)
            waitUntil { value.label != before }
            levels[lane] = value.label
        }
        // An explicit English UI choice is both localized and persisted;
        // automatic English remains the initial clean-Simulator preference.
        let languageValue = app.staticTexts["languageValue"]
        XCTAssertEqual(languageValue.label, "Automatic")
        focusViaRemote(app.buttons["languageNext"])
        remote.press(.select)
        waitLabel(languageValue, "English (US)")
        screenshot("05-settings-en-US")
        app.terminate()
        app.launch()
        waitFocus(open)
        remote.press(.right)
        waitFocus(app.buttons["openGuide"])
        remote.press(.right)
        waitFocus(app.buttons["openSettings"])
        remote.press(.select)
        focusViaRemote(motion)
        XCTAssertEqual(languageValue.label, "English (US)", "Manual language must survive process restart")
        XCTAssertEqual(motion.label, saved, "Reduced-motion choice must survive process restart")
        for (lane, value) in levels {
            XCTAssertEqual(app.staticTexts[lane + "Value"].label, value, "\(lane) gain must survive process restart")
        }
        remote.press(.menu)
        waitFocus(open)
        remote.press(.select)
        waitFocus(transport)
        if saved == "On" {
            XCTAssertTrue(app.staticTexts["staticVisual"].exists)
        }
    }

    private func openCatalogViaRemote() {
        waitFocus(app.buttons["openLesson"])
        remote.press(.right)
        waitFocus(app.buttons["openGuide"])
        remote.press(.right)
        waitFocus(app.buttons["openSettings"])
        remote.press(.right)
        waitFocus(app.buttons["openCatalog"])
        remote.press(.select)
    }

    func testOfflineCatalogReadingFilteringAndFavorites() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US", "-ocftv.language", "en-US"]
        app.launch()
        openCatalogViaRemote()
        waitLabel(app.staticTexts["catalogHeading"], "OCF function guides")
        waitLabel(app.staticTexts["catalogPageValue"], "Page 1 / 10")
        waitLabel(app.staticTexts["catalogCount"], "59")
        let first = app.buttons["function-OCF-AUT-001"]
        focusViaRemote(first)
        screenshot("catalog-all-en-US")
        remote.press(.select)
        waitLabel(app.staticTexts["functionHeading"], "Automatic Action")
        waitLabel(app.staticTexts["functionSection"], "Overview")
        let next = app.buttons["functionNext"]
        focusViaRemote(next)
        remote.press(.select)
        waitLabel(app.staticTexts["functionSection"], "Cue instructions · Plus Automate")
        XCTAssertTrue(app.staticTexts["1. Choose the activity you want to perform."].exists)
        screenshot("catalog-cue-en-US")
        let favorite = app.buttons["favoriteFunction"]
        focusViaRemote(favorite)
        waitLabel(favorite, "Add favorite")
        remote.press(.select)
        waitLabel(favorite, "Remove favorite")
        remote.press(.menu)
        waitLabel(app.staticTexts["catalogHeading"], "OCF function guides")
        let filter = app.buttons["favoriteFilter"]
        focusViaRemote(filter)
        remote.press(.select)
        waitLabel(app.staticTexts["catalogCount"], "1")
        XCTAssertTrue(first.exists)
        screenshot("catalog-favorites-en-US")
        focusViaRemote(filter)
        remote.press(.select)
        waitLabel(app.staticTexts["catalogCount"], "59")
        let categoryNext = app.buttons["categoryNext"]
        focusViaRemote(categoryNext)
        remote.press(.select)
        waitLabel(app.staticTexts["categoryValue"], "Automation")
        waitLabel(app.staticTexts["catalogCount"], "1")
        focusViaRemote(app.buttons["categoryPrevious"])
        remote.press(.select)
        waitLabel(app.staticTexts["categoryValue"], "All categories")
        focusViaRemote(app.buttons["catalogNext"], preferVertical: true)
        remote.press(.select)
        waitLabel(app.staticTexts["catalogPageValue"], "Page 2 / 10")
        XCTAssertFalse(first.exists)
        screenshot("catalog-page2-en-US")
        app.terminate()
        app.launch()
        openCatalogViaRemote()
        focusViaRemote(filter)
        remote.press(.select)
        waitLabel(app.staticTexts["catalogCount"], "1")
        focusViaRemote(first)
        remote.press(.select)
        waitLabel(favorite, "Remove favorite")
        // Restore the clean state through the real UI, not test injection.
        focusViaRemote(favorite)
        remote.press(.select)
        waitLabel(favorite, "Add favorite")
    }

    func testFiveLocaleLibraryAndGuide() {
        continueAfterFailure = false
        let locales = [("en-US", "en_US", "Library", "Guide", "Choose one practice", "OCF function guides", "Automatic Action", "Overview"),
                       ("es", "es_ES", "Biblioteca", "Guía", "Elige una práctica", "Guías de funciones OCF", "Acción automática", "Descripción general"),
                       ("pt-BR", "pt_BR", "Biblioteca", "Guia", "Escolha uma prática", "Guias de funções do OCF", "Ação automática", "Visão geral"),
                       ("fr", "fr_FR", "Bibliothèque", "Guide", "Choisir une pratique", "Guides des fonctions OCF", "Action automatique", "Présentation"),
                       ("zh-Hans", "zh_CN", "资料库", "指南", "选择一项练习", "OCF 功能指南", "动作自动化", "概述")]
        for (language, locale, library, guide, section, catalog, functionTitle, overview) in locales {
            if app.state != .notRunning { app.terminate() }
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                                   "-ocftv.language", language]
            app.launch()
            let open = app.buttons["openLesson"]
            waitFocus(open)
            waitLabel(app.staticTexts["libraryHeading"], library)
            XCTAssertTrue(open.isEnabled)
            screenshot("library-\(language)")
            remote.press(.right)
            waitFocus(app.buttons["openGuide"])
            remote.press(.select)
            waitLabel(app.staticTexts["guideHeading"], guide)
            waitLabel(app.staticTexts["guideSection"], section)
            screenshot("guide-\(language)")
            remote.press(.menu)
            openCatalogViaRemote()
            waitLabel(app.staticTexts["catalogHeading"], catalog)
            let card = app.buttons["function-OCF-AUT-001"]
            focusViaRemote(card)
            screenshot("catalog-\(language)")
            remote.press(.select)
            waitLabel(app.staticTexts["functionHeading"], functionTitle)
            waitLabel(app.staticTexts["functionSection"], overview)
            screenshot("function-\(language)")
        }
    }
}
