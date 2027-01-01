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
        let supported = try request.supportedRecognitionLanguages()
        let wanted = ["en","es","pt","fr"]
        let chosen = wanted.compactMap { prefix in
            supported.first(where: { $0 == prefix || $0.hasPrefix(prefix+"-") })
        }
        if !chosen.isEmpty { request.recognitionLanguages = chosen }
        if #available(iOS 16.0, *) { request.automaticallyDetectsLanguage = true }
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
        let known = ["Library","Quick Play","Listen","Create","Settings","Welcome to OCF Preview","Take quick tour","Browse official recordings","Add WAV, FLAC, MP3 or M4A","Signal bed","Record a spoken clip"]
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
        let known = ["Library","Quick Play","Listen","Create","Settings","Welcome to OCF Preview","Take quick tour","Browse official recordings","Add WAV, FLAC, MP3 or M4A","Signal bed","Record a spoken clip"]
        let observed=try recognized(app)
        print("OCF_IOS_RENDER_KNOWN",known.filter { !renderedBoxes($0,in:observed).isEmpty })
        XCTFail("No unique accessible or rendered exact control for \(label)")
        throw NSError(domain: "OCFAppleUI",code:2)
    }

    private func tapNavigation(_ app: XCUIApplication, labels: [String], targetIndex: Int) throws {
        let deadline = Date().addingTimeInterval(20)
        repeat {
            let lines = try recognized(app)
            let sets=labels.map { renderedBoxes($0,in:lines) }
            // The observed exact four-tab row, not a guessed bottom-screen
            // coordinate. Text in the content pane is never a navigation tab.
            func aligned(_ boxes: [CGRect]) -> Bool {
                let ys=boxes.map(\.midY)
                let height=boxes.map(\.height).max() ?? 0
                guard let low=ys.min(),let high=ys.max(),height>0 else { return false }
                return high-low <= height*1.5
            }
            var hits:[CGRect]=[]
            for a in sets[0] {
                for b in sets[1] where a.midX<b.midX {
                    for c in sets[2] where b.midX<c.midX {
                        for d in sets[3] where c.midX<d.midX {
                            let row=[a,b,c,d]
                            let target=row[targetIndex]
                            if aligned(row), !hits.contains(where:{abs($0.midX-target.midX)<0.002 && abs($0.midY-target.midY)<0.002}) {
                                hits.append(target)
                            }
                        }
                    }
                }
            }
            if hits.count==1,let target=hits.first {
                app.coordinate(withNormalizedOffset:CGVector(dx:target.midX,dy:1-target.midY)).tap()
                print("OCF_IOS_NAV_CLUSTER_TOUCH",labels[targetIndex])
                return
            }
            RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        } while Date()<deadline
        let lines=try recognized(app)
        print("OCF_IOS_NAV_COUNTS",labels.map{renderedBoxes($0,in:lines).count})
        XCTFail("No unique rendered control in exact observed navigation row")
        throw NSError(domain:"OCFAppleUI",code:3)
    }

    private func tapLibraryNavigation(_ app: XCUIApplication) throws {
        try tapNavigation(app,labels:["Play","Library","Create","Settings"],targetIndex:1)
    }

    // All option names use the app's literal self-language labels. Locale
    // persistence is witnessed after a genuine app termination and relaunch,
    // not by changing simulator OS language or writing the app's preferences.
    private struct LanguageProof {
        let code: String
        let nav: [String]
        let heading: String
        let option: String
    }
    private let languages = [
        LanguageProof(code:"en",nav:["Play","Library","Create","Settings"],heading:"App language",option:"English"),
        LanguageProof(code:"es",nav:["Escuchar","Biblioteca","Crear","Ajustes"],heading:"Idioma de la aplicación",option:"Español"),
        LanguageProof(code:"pt-BR",nav:["Ouvir","Biblioteca","Criar","Configurações"],heading:"Idioma do aplicativo",option:"Português"),
        LanguageProof(code:"fr",nav:["Écouter","Bibliothèque","Créer","Paramètres"],heading:"Langue de l’application",option:"Français"),
    ]

    private func languageControl(_ app: XCUIApplication, heading:String, current:String, touch:Bool) throws {
        // Reveal the actual Settings language heading and locate its selected
        // value adjacent below it. A word elsewhere in the explanatory text
        // (such as English fallback) is not a selected-control witness.
        for _ in 0..<12 {
            let lines=try recognized(app)
            let headings=renderedBoxes(heading,in:lines)
            if !headings.isEmpty {
                let values=renderedBoxes(current,in:lines)
                var matches:[CGRect]=[]
                for h in headings {
                    for v in values {
                        let distance=h.midY-v.midY
                        let height=max(h.height,v.height)
                        if distance>0 && distance<=height*6 &&
                           !matches.contains(where:{abs($0.midX-v.midX)<0.002 && abs($0.midY-v.midY)<0.002}) {
                            matches.append(v)
                        }
                    }
                }
                // Prefer the native accessible value if it is unique and the
                // rendered adjacent-control relationship is also witnessed.
                if matches.count==1,let value=matches.first {
                    if touch {
                        if let ax=accessible(app,current) {ax.tap()}
                        else {app.coordinate(withNormalizedOffset:CGVector(dx:value.midX,dy:1-value.midY)).tap()}
                    }
                    return
                }
            }
            app.swipeUp()
            RunLoop.current.run(until:Date().addingTimeInterval(0.3))
        }
        XCTFail("Did not witness an exact selected language control next to the Settings label")
        throw NSError(domain:"OCFAppleUI",code:4)
    }

    private func chooseLanguageOption(_ app: XCUIApplication, _ targetIndex:Int) throws {
        // The actual popup must contain all four self-language options. If
        // an underlying description repeats a token, require one aligned,
        // ordered vertical option cluster instead of guessing which text.
        let names=languages.map(\.option)
        let deadline=Date().addingTimeInterval(20)
        repeat {
            let lines=try recognized(app)
            let sets=names.map{renderedBoxes($0,in:lines)}
            var hits:[CGRect]=[]
            for a in sets[0]{
                for b in sets[1] where a.midY>b.midY{
                    for c in sets[2] where b.midY>c.midY{
                        for d in sets[3] where c.midY>d.midY{
                            let row=[a,b,c,d]
                            let heights=row.map(\.height)
                            let gapLimit=(heights.max() ?? 0)*6
                            let aligned=row.map(\.minX)
                            guard gapLimit>0,(aligned.max()!-aligned.min()!)<0.10,
                                  a.midY-b.midY<=gapLimit,b.midY-c.midY<=gapLimit,c.midY-d.midY<=gapLimit else{continue}
                            let selected=row[targetIndex]
                            if !hits.contains(where:{abs($0.midX-selected.midX)<0.002 && abs($0.midY-selected.midY)<0.002}) {hits.append(selected)}
                        }
                    }
                }
            }
            if hits.count==1,let target=hits.first{
                app.coordinate(withNormalizedOffset:CGVector(dx:target.midX,dy:1-target.midY)).tap()
                print("OCF_IOS_MARKED_LOCALE_SELECTED",languages[targetIndex].code)
                return
            }
            RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        }while Date()<deadline
        XCTFail("No unique observed ordered four-language option cluster")
        throw NSError(domain:"OCFAppleUI",code:5)
    }

    func testMarkedLanguageChoicesAndColdPersistence() throws {
        continueAfterFailure=false
        let app=XCUIApplication(bundleIdentifier:id)
        app.launchArguments=["-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
        defer{app.terminate()}
        var current=languages[0]
        try tapNavigation(app,labels:current.nav,targetIndex:3)
        try languageControl(app,heading:current.heading,current:"Follow device",touch:true)
        for index in [0,1,2,3,0] {
            if index != 0 || current.code != "en" {
                try languageControl(app,heading:current.heading,current:current.option,touch:true)
            }
            try chooseLanguageOption(app,index)
            current=languages[index]
            // Require the selected translated Settings label before relaunch,
            // then prove the same selected option in a new process.
            try languageControl(app,heading:current.heading,current:current.option,touch:false)
            app.terminate()
            app.launch()
            try tapNavigation(app,labels:current.nav,targetIndex:3)
            try languageControl(app,heading:current.heading,current:current.option,touch:false)
            print("OCF_IOS_MARKED_LOCALE_COLD_PERSIST_PASS",current.code)
        }
    }

    private func presentLibrary(_ app: XCUIApplication) throws {
        if app.staticTexts["Welcome to OCF Preview"].exists {
            // Exact public controls only. The quick tour can be dismissed.
            for label in ["Close", "Skip", "Done"] where app.buttons[label].isHittable {
                app.buttons[label].tap()
                break
            }
        }
        try tapLibraryNavigation(app)
        try witness(app, "Add WAV, FLAC, MP3 or M4A")
    }

    private func openPicker(_ app: XCUIApplication) throws {
        try tap(app, "Add WAV, FLAC, MP3 or M4A")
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
        try witness(app, "Add WAV, FLAC, MP3 or M4A")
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
