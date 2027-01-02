// SPDX-License-Identifier: Apache-2.0
import XCTest
import CoreGraphics
#if OCF_TV_GUIDED_TEST
import UIKit
#endif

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

    // Read identity, focus and geometry from one immutable accessibility
    // hierarchy snapshot. XCUIElement positional queries are not references:
    // a D-pad move can scroll a lazy grid and invalidate its previous index.
    // XCUIElementSnapshot provides the actual current attributes and children.
    // Up from Box Save symbol reaches the real focused glyph TextField;
    // navigation must account for it, not report that focus disappeared.
    // https://developer.apple.com/documentation/xcuiautomation/xcuielementsnapshot
    private func focusedControlSnapshot() throws -> (identifier: String, frame: CGRect)? {
        var matches: [(identifier: String, frame: CGRect)] = []
        @MainActor func collect(_ node: any XCUIElementSnapshot) {
            if (node.elementType == .button || node.elementType == .textField) && node.hasFocus {
                matches.append((node.identifier, node.frame))
            }
            for child in node.children { collect(child) }
        }
        collect(try app.snapshot())
        guard matches.count <= 1 else {
            XCTFail("Ambiguous native focused controls: \(matches.map { $0.identifier })")
            return nil
        }
        return matches.first
    }

    private func focusDirectionPlan(dx: CGFloat, dy: CGFloat, preferVertical: Bool,
                                    firstVisit: Bool) -> (primary: XCUIRemote.Button, fallback: XCUIRemote.Button?) {
        let horizontal: XCUIRemote.Button = dx >= 0 ? .right : .left
        let vertical: XCUIRemote.Button = dy > 0 ? .down : .up
        if preferVertical && firstVisit && abs(dy) > 20 {
            return (vertical, abs(dx) > 20 ? horizontal : nil)
        } else if abs(dx) > 110 || (preferVertical && !firstVisit && abs(dx) > 20) {
            return (horizontal, abs(dy) > 20 ? vertical : nil)
        } else if abs(dy) > 20 {
            return (vertical, abs(dx) > 20 ? horizontal : nil)
        }
        return (horizontal, nil)
    }

    // The exact pre-fix AX centers (New 391/392, Item 540/476,
    // tray-11 643.5/308) reproduced the vertical two-node oscillation.
    // This is deterministic direction-policy evidence, NOT simulator focus.
    private func assertBoxFocusDirectionRegression() {
        let item = focusDirectionPlan(dx: -149, dy: -84, preferVertical: true, firstVisit: true)
        XCTAssertEqual(item.primary, .up)
        let tray = focusDirectionPlan(dx: -252.5, dy: 84, preferVertical: true, firstVisit: true)
        XCTAssertEqual(tray.primary, .down)
        let revisit = focusDirectionPlan(dx: -149, dy: -84, preferVertical: true, firstVisit: false)
        XCTAssertEqual(revisit.primary, .left)
        XCTAssertEqual(revisit.fallback, .up)
    }

    // Native focus after navigation may follow the previous spatial position.
    // Move using the simulated Siri Remote, not a test-only app route or tap.
    private func focusViaRemote(_ target: XCUIElement, preferVertical: Bool = false) {
        let appeared = target.waitForExistence(timeout: 8)
        XCTAssertTrue(appeared)
        guard appeared else { return }
        do {
            var visited = Set<String>()
            for _ in 0..<12 {
                guard target.exists else { XCTFail("Native focus target disappeared"); return }
                if target.hasFocus { return }
                guard let current = try focusedControlSnapshot(), !current.identifier.isEmpty else {
                    XCTFail("No identified native focused control")
                    return
                }
                let firstVisit = visited.insert(current.identifier).inserted
                let targetFrame = target.frame
                let dx = targetFrame.midX - current.frame.midX
                let dy = targetFrame.midY - current.frame.midY
                print("OCF native focus route: \(current.identifier) -> \(target.identifier)")
                // Align columns first when the target is far to one side. Then
                // navigate vertically with the remote through the real layout.
                // The catalog header and pager have different horizontal centers.
                // Traverse the intervening card rows first for that real route;
                // horizontal-only alignment otherwise oscillates between the two
                // header arrows, as observed in native attempt 4.
                // In the box editor, Up from Item reached tray-11 and Down
                // returned to Item when New was offset left of both. Change
                // axis on revisits instead of repeating that vertical cycle.
                // After each press, inspect a fresh snapshot, never dereference
                // a button captured before the accessibility hierarchy changed.
                let plan = focusDirectionPlan(dx: dx, dy: dy, preferVertical: preferVertical, firstVisit: firstVisit)
                remote.press(plan.primary)
                if let fallback = plan.fallback,
                   try focusedControlSnapshot()?.identifier == current.identifier {
                    remote.press(fallback)
                }
            }
            waitFocus(target)
        } catch {
            XCTFail("Unable to capture actual native focus: \(error)")
        }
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

    func testAVisualPracticeTimerAndIndependentAudio() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US", "-ocftv.language", "en-US"]
        app.launch()
        waitFocus(app.buttons["openLesson"])
        for id in ["openGuide", "openSettings", "openCatalog", "openVisualPractice"] {
            remote.press(.right); waitFocus(app.buttons[id])
        }
        remote.press(.select)
        waitLabel(app.staticTexts["visualHeading"], "Visual practice")
        waitLabel(app.staticTexts["visualStatus"], "Ready")
        waitLabel(app.staticTexts["visualProcedure"], "Focus · Plus Focus")
        let duration = app.buttons["visualDuration"]
        focusViaRemote(duration)
        for value in ["Timer: 10 min", "Timer: 20 min", "Timer: 30 min"] {
            remote.press(.select); waitLabel(duration, value)
        }
        let loop = app.buttons["visualRepeat"]
        focusViaRemote(loop); remote.press(.select); waitLabel(loop, "Repeat timer: On")
        let visualMotion = app.buttons["visualMotion"]
        focusViaRemote(visualMotion); remote.press(.select); waitLabel(visualMotion, "Motion: Off")
        XCTAssertTrue(app.staticTexts["visualStaticStatus"].exists)
        let expand = app.buttons["visualExpand"]
        focusViaRemote(expand); remote.press(.select); waitLabel(expand, "Windowed view")
        let choose = app.buttons["visualChooseGuide"]
        focusViaRemote(choose); remote.press(.select); waitLabel(app.staticTexts["visualProcedure"], "Relax · Plus Relax")
        remote.press(.select); waitLabel(app.staticTexts["visualProcedure"], "Reset · Plus Reset")
        remote.press(.select); waitLabel(app.staticTexts["visualProcedure"], "Focus · Plus Focus")
        waitLabel(app.staticTexts["visualStepText"], "Inhale.")
        focusViaRemote(app.buttons["visualNextStep"]); remote.press(.select)
        waitLabel(app.staticTexts["visualStepText"], "Hold your breath.")
        screenshot("visual-practice-manual-en-US")
        let timer = app.buttons["visualTransport"]
        focusViaRemote(timer); remote.press(.select)
        waitLabel(app.staticTexts["visualStatus"], "Playing")
        waitUntil { self.app.staticTexts["visualClock"].label != "00:00 / 30:00" }
        remote.press(.playPause); waitLabel(app.staticTexts["visualStatus"], "Paused")
        let before = app.staticTexts["visualClock"].label
        Thread.sleep(forTimeInterval: 1.2)
        XCTAssertEqual(app.staticTexts["visualClock"].label, before)
        focusViaRemote(app.buttons["visualSeekForward"]); remote.press(.select)
        waitUntil { self.app.staticTexts["visualClock"].label != before }
        waitLabel(app.staticTexts["visualStatus"], "Paused")
        // The written step never automatically follows the visual timer.
        waitLabel(app.staticTexts["visualStepText"], "Hold your breath.")
        screenshot("visual-practice-fullscreen-en-US")
        focusViaRemote(app.buttons["visualStop"]); remote.press(.select)
        waitLabel(app.staticTexts["visualStatus"], "Stopped")
        waitLabel(app.staticTexts["visualClock"], "00:00 / 30:00")
        remote.press(.menu); waitFocus(app.buttons["openLesson"])
        app.terminate(); app.launch()
        // Test actual UserDefaults restoration after process exit.
        focusViaRemote(app.buttons["openVisualPractice"]); remote.press(.select)
        waitLabel(duration, "Timer: 30 min"); waitLabel(loop, "Repeat timer: On")
        waitLabel(expand, "Windowed view"); waitLabel(visualMotion, "Motion: Off")
        XCTAssertTrue(app.staticTexts["visualStaticStatus"].exists)
        remote.press(.menu); waitFocus(app.buttons["openLesson"])
        // Enter from a running native audio lesson. The silent overlay neither
        // stops nor seeks the audio, and returning preserves its real clock.
        remote.press(.select); waitFocus(app.buttons["transport"])
        remote.press(.select); waitLabel(app.staticTexts["transportStatus"], "Playing")
        waitUntil { self.elapsed() >= 1 }; let audioBefore = elapsed()
        focusViaRemote(app.buttons["lessonVisualPractice"]); remote.press(.select)
        waitLabel(app.staticTexts["visualAudioStatus"], "Independent audio lesson: Playing")
        focusViaRemote(timer); remote.press(.select)
        waitLabel(app.staticTexts["visualStatus"], "Playing")
        remote.press(.playPause); waitLabel(app.staticTexts["visualStatus"], "Paused")
        waitLabel(app.staticTexts["visualAudioStatus"], "Independent audio lesson: Playing")
        screenshot("visual-practice-audio-independent-en-US")
        remote.press(.menu); waitLabel(app.staticTexts["transportStatus"], "Playing")
        XCTAssertGreaterThan(elapsed(), audioBefore)
        remote.press(.playPause); waitLabel(app.staticTexts["transportStatus"], "Paused")
        let audioPaused = elapsed()
        focusViaRemote(app.buttons["lessonVisualPractice"]); remote.press(.select)
        waitLabel(app.staticTexts["visualAudioStatus"], "Independent audio lesson: Paused")
        remote.press(.menu); waitLabel(app.staticTexts["transportStatus"], "Paused")
        XCTAssertEqual(elapsed(), audioPaused)
        waitFocus(app.buttons["transport"])
        focusViaRemote(app.buttons["stop"]); remote.press(.select)
        waitLabel(app.staticTexts["transportStatus"], "Stopped")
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
    #if DEBUG && targetEnvironment(simulator)
    func testVerifiedRecordingCacheAndRemotePlayback() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US"]
        app.launch()
        focusViaRemote(app.buttons["browseRecordings"], preferVertical: true)
        remote.press(.select)
        let real = app.buttons["recording-asset-6f093329c04d5da66924438f083d7fe68ef4a1496ae0125c7e58e2a176426e7e"]
        focusViaRemote(real); remote.press(.select)
        waitLabel(app.staticTexts["recordingTitle"], "Automatic Action")
        let metadata = app.staticTexts["recordingMetadata"]
        XCTAssertTrue(metadata.label.contains("en-US"))
        XCTAssertTrue(metadata.label.contains("Mike — Original Voice"))
        screenshot("recording-metadata-en-US")
        // No download of an actual official recording during proof.
        app.terminate()

        app.launchArguments = ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US", "-ocf-tv-recording-fixture"]
        app.launch()
        focusViaRemote(app.buttons["browseRecordings"], preferVertical: true)
        remote.press(.select)
        let fixture = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "recording-asset-")).firstMatch
        focusViaRemote(fixture); remote.press(.select)
        waitLabel(app.staticTexts["recordingTitle"], "Synthetic cache test recording")
        let download = app.buttons["downloadRecording"]
        focusViaRemote(download); remote.press(.select)
        let cancel = app.buttons["cancelRecording"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["recordingProgress"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 0.6)
        focusViaRemote(cancel); remote.press(.select)
        waitLabel(app.staticTexts["recordingState"], "Partial download")
        XCTAssertFalse(app.buttons["playRecording"].exists)
        screenshot("recording-partial-en-US")
        focusViaRemote(download); remote.press(.select)
        waitLabel(app.staticTexts["recordingState"], "Saved offline")
        let play = app.buttons["playRecording"]
        focusViaRemote(play); remote.press(.select)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Playing")
        func clock() -> Int {
            let label = app.staticTexts["recordingClock"].label.split(separator: " ").first ?? ""
            let parts = label.split(separator: ":").compactMap { Int($0) }
            return parts.count == 2 ? parts[0]*60+parts[1] : -1
        }
        waitUntil { clock() >= 1 }
        screenshot("recording-playing-en-US")
        remote.press(.playPause)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Paused")
        let at = clock(); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(clock(), at)
        focusViaRemote(app.buttons["recordingForward10"]); remote.press(.select)
        waitUntil { clock() >= at + 9 }
        waitLabel(app.staticTexts["recordingTransportStatus"], "Paused")
        screenshot("recording-paused-seek-en-US")
        remote.press(.playPause)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Playing")
        focusViaRemote(app.buttons["recordingStop"]); remote.press(.select)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Stopped")
        remote.press(.playPause)
        Thread.sleep(forTimeInterval: 0.5)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Stopped")
        app.terminate()

        // Cold reopen uses the synthetic transport, which cannot access the
        // internet. The already verified complete file must be playable.
        app.launch()
        focusViaRemote(app.buttons["downloadedRecordings"], preferVertical: true)
        remote.press(.select)
        XCTAssertTrue(fixture.waitForExistence(timeout: 8))
        focusViaRemote(fixture); remote.press(.select)
        waitLabel(app.staticTexts["recordingState"], "Saved offline")
        screenshot("recording-cold-offline-en-US")
        focusViaRemote(play); remote.press(.select)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Playing")
        focusViaRemote(app.buttons["recordingStop"]); remote.press(.select)
        waitLabel(app.staticTexts["recordingTransportStatus"], "Stopped")
        remote.press(.menu)
        let remove = app.buttons["removeRecording"]
        focusViaRemote(remove); remote.press(.select)
        waitLabel(app.staticTexts["recordingState"], "Not downloaded")
        XCTAssertFalse(play.exists)
    }
    #endif

    #if OCF_TV_GUIDED_TEST
    /// Explicit held-only test. Compile with OCF_TV_GUIDED_TEST and stage the
    /// exact GuidedNative manifest into a fresh unsigned simulator app before
    /// running. This is not part of the existing ordinary/recording test gate.
    private func guidedElement(_ identifier:String)->XCUIElement {
        app.descendants(matching:.any).matching(identifier:identifier).firstMatch
    }
    private func guidedCrop(_ element:XCUIElement)->Data? {
        guard element.exists, !element.frame.isEmpty, let cg=app.screenshot().image.cgImage else{return nil}
        let frame=app.frame,scaleX=CGFloat(cg.width)/max(1,frame.width),scaleY=CGFloat(cg.height)/max(1,frame.height),r=element.frame
        // Only the native scene, not buttons, labels or changing clock text.
        let rect=CGRect(x:(r.minX-frame.minX)*scaleX,y:(r.minY-frame.minY)*scaleY,width:r.width*scaleX,height:r.height*scaleY).insetBy(dx:2,dy:2).integral
        guard let crop=cg.cropping(to:rect) else{return nil};return UIImage(cgImage:crop).pngData()
    }
    func testHeldGuidedOriginalSceneRemoteSmoke() {
        continueAfterFailure = false
        assertBoxFocusDirectionRegression()
        app.launchArguments.append("-ocf-tv-guided-clock-witness")
        app.launch()
        let open=app.buttons["openManualDetailedVisual"]
        XCTAssertTrue(open.waitForExistence(timeout:12),"Exact staged guided data must expose the native practice route")
        focusViaRemote(open,preferVertical:true);remote.press(.select)
        // The real couch workflow must expose the official bed selector and
        // its explicit download action without making any request on selection.
        let audioSettings=app.buttons["manualVisualAudio"]
        XCTAssertTrue(audioSettings.waitForExistence(timeout:8))
        let mode=app.buttons["manualDetailedMode"]
        waitFocus(mode)
        // A real single D-pad Up must reach the adjoining audio control;
        // the previous distant top-right header failed this on the simulator.
        remote.press(.up);waitFocus(audioSettings)
        screenshot("guided-native-audio-control-focus")
        remote.press(.right);waitFocus(app.buttons["manualDetailedClose"])
        remote.press(.left);waitFocus(audioSettings)
        remote.press(.select)
        XCTAssertTrue(app.buttons["guidedAudio-close"].waitForExistence(timeout:8),"Audio settings must actually open after selecting the focused control")
        let bed=app.buttons["guidedAudio-source-0"],download=app.buttons["guidedAudio-bedDownload"],audioPlay=app.buttons["guidedAudio-play"]
        XCTAssertTrue(bed.waitForExistence(timeout:8));focusViaRemote(bed,preferVertical:true)
        // Fresh artifact/Simulator defaults to Off. Select one exact metadata
        // offer, not a downloaded recording or bundled audio substitute.
        remote.press(.select)
        XCTAssertTrue(download.waitForExistence(timeout:8));XCTAssertTrue(bed.label.contains("Farfield"));XCTAssertTrue(download.isEnabled)
        XCTAssertFalse(audioPlay.isEnabled,"Absent official bed must not start or trigger network automatically")
        screenshot("guided-native-official-bed-selection")
        // The actual simulator reached the first row but could not reach Done
        // in the distant header. Assert both real D-pad directions after a
        // longer selected title changes that row's width, then return.
        let done=app.buttons["guidedAudio-close"]
        waitFocus(bed)
        remote.press(.up);waitFocus(done)
        screenshot("guided-native-audio-done-focus")
        remote.press(.down);waitFocus(bed)
        remote.press(.up);waitFocus(done);remote.press(.select)
        waitFocus(mode)
        screenshot("guided-native-mode-return-after-done")
        // The native failure after Done restored focus to Choose audio rather
        // than Mode. The route must restore Mode every time, but still allow
        // the real D-pad to navigate directly to its neighboring audio control.
        remote.press(.up);waitFocus(audioSettings)
        remote.press(.down);waitFocus(mode)
        remote.press(.up);waitFocus(audioSettings);remote.press(.select)
        XCTAssertTrue(done.waitForExistence(timeout:8))
        // Menu is the other actual dismissal path. Do not select a different
        // source or start a fetch to exercise it.
        remote.press(.menu);waitFocus(mode)
        screenshot("guided-native-mode-return-after-menu")
        let transport=app.buttons["manualDetailedTransport"]
        let identifiers=["manualDetailedSurface","manualDetailedSurface","manualDetailedSurface","manualDetailedSurface","manualDetailedSurface","manualDetailedSurface","manualPathsAuroraSurface","manualPathsFallsSurface","manualPathsFallsSurface","manualPathsFallsSurface","manualPathsSeaSurface","manualPathsSeaSurface","manualPathsWoodsSurface","manualPathsWoodsSurface"]
        var previousPausedPathScene:Data?
        for (i,identifier) in identifiers.enumerated(){
            let surface=guidedElement(identifier)
            XCTAssertTrue(surface.waitForExistence(timeout:15),"Actual native detailed scene must be ready for mode \(i); never accept missing-renderer text")
            guard let before=guidedCrop(surface) else{XCTFail("Missing actual native scene pixel evidence for mode \(i)");return}
            XCTAssertGreaterThan(before.count,128)
            // Adjacent modes can share an MTKView representable type, but not
            // the old native renderer/delegate. Compare real scene-only crops
            // immediately after each within-family switch, before playback.
            if [8,9,11,13].contains(i){
                guard let previous=previousPausedPathScene else{XCTFail("Missing previous native Paths scene evidence");return}
                XCTAssertNotEqual(previous,before,"Scene switch must display the new renderer, not retain the previous paused scene, mode \(i)")
            }
            screenshot("guided-native-manual-mode-\(i)-paused")
            let time=app.staticTexts["manualDetailedTime"]
            XCTAssertTrue(time.exists,"Actual source clock must be exposed for mode \(i)")
            func currentClock()->(String,Double?,Double?){
                let parts=time.label.split(separator:"|")
                let wind=parts.count>1 ? Double(parts[1].dropFirst("wind=".count)):nil
                let distance=parts.count>2 ? Double(parts[2].dropFirst("distance=".count)):nil
                return (String(parts.first ?? ""),wind,distance)
            }
            let startTime=currentClock()
            focusViaRemote(transport,preferVertical:true);remote.press(.select)
            Thread.sleep(forTimeInterval:2.0)
            let activeTime=currentClock()
            XCTAssertNotEqual(startTime.0,activeTime.0,"Actual visual clock must advance for mode \(i)")
            if i>=6 {
                guard let beforeWind=startTime.1,let afterWind=activeTime.1 else{XCTFail("Missing actual Paths wind witness for mode \(i)");return}
                XCTAssertGreaterThan(afterWind,beforeWind,"Paths motion input must advance independently of the clock label for mode \(i)")
                if [7,8,11,12,13].contains(i){
                    guard let beforeDistance=startTime.2,let afterDistance=activeTime.2 else{XCTFail("Missing actual Paths distance witness");return}
                    XCTAssertGreaterThan(afterDistance,beforeDistance,"Paths walking input must advance for mode \(i)")
                }
            }
            screenshot("guided-native-manual-mode-\(i)-running")
            guard let after=guidedCrop(surface) else{XCTFail("Missing running scene pixels for mode \(i)");return}
            XCTAssertGreaterThan(after.count,128)
            // Source Energy Ball spends the initial seconds in a retained
            // heart seed and source box starts with a closed lid; do not
            // mistake an intentionally still phase for a frozen renderer.
            if [0,2,4,6,7,8,9,10,11,12,13].contains(i){XCTAssertNotEqual(before,after,"Expected genuine changing scene pixels, not clock/label changes, mode \(i)")}
            focusViaRemote(transport,preferVertical:true);let runningLabel=transport.label;remote.press(.select)
            if i>=6 {
                waitUntil({transport.label != runningLabel},timeout:8)
                let held=time.label;Thread.sleep(forTimeInterval:0.5);XCTAssertEqual(time.label,held,"Pause must hold source clock, wind, and distance for mode \(i)")
            }
            if i>=6 {
                guard let pausedCrop=guidedCrop(surface) else{XCTFail("Missing paused native Paths scene pixels");return}
                previousPausedPathScene=pausedCrop
            }
            screenshot("guided-native-manual-mode-\(i)-playing-paused")
            if i==5 {
                let editor=app.buttons["manualDetailedChooseBoxSymbols"];focusViaRemote(editor,preferVertical:true);remote.press(.select)
                let add=app.buttons["boxEditor-new"],duplicate=app.buttons["boxEditor-duplicate"]
                XCTAssertTrue(add.waitForExistence(timeout:8));XCTAssertTrue(duplicate.exists);XCTAssertFalse(duplicate.isEnabled)
                focusViaRemote(add,preferVertical:true);waitFocus(add)
                XCTAssertFalse(duplicate.hasFocus,"Disabled Duplicate must not capture native remote focus")
                screenshot("guided-native-box-new-focus");remote.press(.select)
                let field=app.textFields["boxEditor-name"];XCTAssertTrue(field.waitForExistence(timeout:8))
                // Native menu must escape the focused field without closing
                // the whole visual route; source user report was a focus trap.
                remote.press(.menu);waitFocus(app.buttons["boxEditor-commit"])
                remote.press(.select)
                let done=app.buttons["boxEditor-done"];focusViaRemote(done,preferVertical:true);waitFocus(done)
                screenshot("guided-native-box-done-focus");remote.press(.select)
                XCTAssertTrue(surface.waitForExistence(timeout:8));screenshot("guided-box-synthetic-personal-object-return")
            }
            focusViaRemote(mode,preferVertical:true);remote.press(.select)
        }
        let studioSurface=guidedElement("pathsStudioSurface");XCTAssertTrue(studioSurface.waitForExistence(timeout:15))
        focusViaRemote(app.buttons["pathsStudio-play"],preferVertical:true);remote.press(.select)
        let position=guidedElement("pathsStudioPosition");let before=position.label;waitUntil({position.label != before},timeout:8)
        remote.press(.playPause);let paused=position.label;Thread.sleep(forTimeInterval:1.2);XCTAssertEqual(position.label,paused,"Independent visual pause must hold actual source preview clock")
        focusViaRemote(app.buttons["pathsStudio-settings"],preferVertical:true);remote.press(.select)
        let slot=app.buttons["pathsStudio-slot"];XCTAssertTrue(slot.waitForExistence(timeout:8));focusViaRemote(slot,preferVertical:true);remote.press(.select)
        XCTAssertTrue(app.buttons["pathsStudio-choice-free"].waitForExistence(timeout:8));focusViaRemote(app.buttons["pathsStudio-choice-free"],preferVertical:true);remote.press(.select)
        focusViaRemote(app.buttons["pathsStudio-finishEdit"],preferVertical:true);remote.press(.select)
        XCTAssertTrue(studioSurface.waitForExistence(timeout:8));screenshot("guided-native-paths-map-return")
    }
    #if OCF_TV_MEGA_TEST
    // D-pad traversal through the actual Sources screen must handle both
    // buttons and native search/title fields without selecting the keyboard.
    private func sourceFocusSnapshot() throws -> (identifier:String,frame:CGRect)? {
        var matches:[(identifier:String,frame:CGRect)]=[]
        @MainActor func collect(_ node:any XCUIElementSnapshot){
            if (node.elementType == .button || node.elementType == .textField || node.elementType == .secureTextField) && node.hasFocus {matches.append((node.identifier,node.frame))}
            for child in node.children{collect(child)}
        }
        collect(try app.snapshot())
        guard matches.count<=1 else{XCTFail("Ambiguous native Sources focused controls");return nil}
        return matches.first
    }
    private func sourceFocusViaRemote(_ target:XCUIElement){
        let appeared=target.waitForExistence(timeout:8);XCTAssertTrue(appeared);guard appeared else{return}
        do{
            var visited=Set<String>()
            for _ in 0..<24{
                guard target.exists else{XCTFail("Native Sources focus target disappeared");return}
                if target.hasFocus{return}
                guard let current=try sourceFocusSnapshot(),!current.identifier.isEmpty else{XCTFail("No identified native Sources focused control");return}
                let frame=target.frame,firstVisit=visited.insert(current.identifier).inserted
                let plan=focusDirectionPlan(dx:frame.midX-current.frame.midX,dy:frame.midY-current.frame.midY,preferVertical:true,firstVisit:firstVisit)
                remote.press(plan.primary)
                // Lazy rows and preview/save controls change after remote
                // presses. Inspect a fresh snapshot instead of stale indices.
                if let fallback=plan.fallback,try sourceFocusSnapshot()?.identifier==current.identifier{remote.press(fallback)}
            }
            waitFocus(target)
        }catch{XCTFail("Unable to capture native Sources focus: \(error)")}
    }
    func testSyntheticCachedSourcesRemoteNavigationAndSave(){
        continueAfterFailure=false
        app.launchArguments=["-AppleLanguages","(en-US)","-AppleLocale","en_US","-ocf-tv-source-ui-fixture"]
        app.launch()
        waitLabel(app.staticTexts["tvSourceStorageFixtureStatus"],"PASS")
        // Enter through the ordinary Library button; the fixture only seeds
        // offline input and cannot provide a remote network implementation.
        focusViaRemote(app.buttons["openSources"],preferVertical:true);remote.press(.select)
        let folder=app.buttons["sources-item-0"],sourceRoot=app.buttons["sources-root"]
        waitUntil({folder.exists && folder.label.contains("Focus folder")},timeout:8)
        sourceFocusViaRemote(folder);remote.press(.select)
        let crumb=app.buttons["sources-crumb-0"]
        XCTAssertTrue(crumb.waitForExistence(timeout:8));XCTAssertTrue(crumb.label.contains("Focus folder"))
        let file=app.buttons["sources-item-0"]
        XCTAssertTrue(file.label.contains("synthetic-signal.wav"))
        XCTAssertFalse(app.buttons["sources-item-1"].exists,"Non-audio file must not appear")
        sourceFocusViaRemote(file);remote.press(.select)
        let focusLevel=app.staticTexts["sources-focus-level"]
        waitLabel(focusLevel,"12")
        let preview=app.buttons["sources-preview"]
        sourceFocusViaRemote(preview);remote.press(.select)
        let stop=app.buttons["sources-stopPreview"]
        XCTAssertTrue(stop.waitForExistence(timeout:8))
        sourceFocusViaRemote(stop);remote.press(.select)
        waitUntil({!stop.exists},timeout:8)
        sourceFocusViaRemote(app.buttons["sources-focusUp"]);remote.press(.select)
        waitLabel(focusLevel,"13")
        sourceFocusViaRemote(app.buttons["sources-save"]);remote.press(.select)
        waitLabel(app.staticTexts["sources-status"],"Audio saved.")
        // Navigate to the parent and re-enter; metadata must be read from the
        // genuine saved registry rather than only the visible edit state.
        sourceFocusViaRemote(sourceRoot);remote.press(.select)
        waitUntil({folder.exists && folder.label.contains("Focus folder")},timeout:8)
        sourceFocusViaRemote(folder);remote.press(.select)
        waitUntil({file.exists && file.label.contains("synthetic-signal.wav")},timeout:8)
        sourceFocusViaRemote(file);remote.press(.select)
        waitLabel(focusLevel,"13")
        screenshot("native-tv-sources-cached-focus-details")
        sourceFocusViaRemote(app.buttons["sources-done"]);remote.press(.select)
        XCTAssertTrue(app.buttons["openSources"].waitForExistence(timeout:8))
    }
    func testSyntheticSourceBookmarkAndRecipeSurviveCacheEviction(){
        app.launchArguments=["-ocf-tv-source-storage-fixture"]
        app.launch()
        let outcome=app.staticTexts["tvSourceStorageFixtureStatus"]
        waitUntil({outcome.exists && (outcome.label == "PASS" || outcome.label.hasPrefix("FAILED:"))},timeout:12)
        XCTAssertEqual(outcome.label,"PASS","Synthetic storage fixture did not pass: \(outcome.label)")
    }
    #endif
    #endif
}
