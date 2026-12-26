// SPDX-License-Identifier: Apache-2.0
import XCTest

final class ReferencePickerUITests: XCTestCase {
    private let id="org.ocfproject.qaReferencePicker"
    private let stem="OCFQA24s"
    private let full="OCFQA24s.wav"

    private func unique(_ app:XCUIApplication,_ label:String,types:[XCUIElement.ElementType]=[]) -> XCUIElement? {
        let rows=app.descendants(matching:.any).matching(NSPredicate(format:
            "label == %@ OR identifier == %@ OR label BEGINSWITH %@",label,label,label+", "))
            .allElementsBoundByIndex.filter{$0.exists && $0.isHittable && $0.isEnabled}
        let preferred=rows.filter{types.contains($0.elementType)}
        if preferred.count==1{return preferred[0]}
        if preferred.isEmpty&&rows.count==1{return rows[0]}
        return nil
    }
    private func tap(_ app:XCUIApplication,_ label:String,types:[XCUIElement.ElementType]=[]) throws {
        let limit=Date().addingTimeInterval(25)
        repeat {
            if let element=unique(app,label,types:types){element.tap();return}
            RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        }while Date()<limit
        XCTFail("Reference missing exact native control: \(label)")
        throw NSError(domain:"OCFReferencePicker",code:1)
    }
    private func tapNativeCancel(_ app:XCUIApplication) throws {
        // The actual OCF picker exposed and used the native Cancel button.
        // The reference's broad descendants query had duplicate wrapper
        // matches; narrow to an exact enabled physical Button instead.
        let deadline=Date().addingTimeInterval(35)
        repeat {
            let rows=app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@","Cancel","Cancel"))
                .allElementsBoundByIndex.filter{$0.exists && $0.isHittable && $0.isEnabled}
            if rows.count==1 {rows[0].tap();print("OCF_REFERENCE_NATIVE_CANCEL_TOUCH");return}
            if let first=rows.first,rows.count>1,first.frame.width>0,first.frame.height>0,
               rows.allSatisfy({$0.label==first.label && $0.frame==first.frame}) {
                // Exact duplicate AX wrappers of the same observed physical
                // native Cancel control, not separate ambiguous targets.
                first.tap();print("OCF_REFERENCE_NATIVE_CANCEL_DUPLICATE_WRAPPER_TOUCH");return
            }
            RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        }while Date()<deadline
        let rows=app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@","Cancel","Cancel")).allElementsBoundByIndex
        print("OCF_REFERENCE_CANCEL_BUTTON_COUNTS",rows.count,rows.filter{$0.exists && $0.isHittable && $0.isEnabled}.count)
        XCTFail("Reference did not expose one exact observed physical native Cancel button")
        throw NSError(domain:"OCFReferencePicker",code:2)
    }
    private func exactCells(_ app:XCUIApplication)->[XCUIElement] {
        app.cells.matching(NSPredicate(format:
            "label == %@ OR label == %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@ OR identifier == %@ OR identifier == %@",
            stem,full,stem+", ",full+", ",stem,full))
            .allElementsBoundByIndex.filter{$0.exists && $0.isHittable && $0.isEnabled}
    }
    private func expectedResult(_ app:XCUIApplication,_ label:String,timeout:TimeInterval)->Bool {
        let result=app.staticTexts["referenceResult"]
        return XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@",label),object:result)],timeout:timeout) == .completed
    }
    func testReferenceCancelAndSelectedScopedDigest() throws {
        continueAfterFailure=false
        let app=XCUIApplication(bundleIdentifier:id)
        app.launchArguments=["-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
        defer{app.terminate()}
        XCTAssertTrue(app.buttons["referenceChoose"].waitForExistence(timeout:15))
        app.buttons["referenceChoose"].tap()
        try tapNativeCancel(app)
        XCTAssertTrue(expectedResult(app,"Reference cancel delegate",timeout:20))
        print("OCF_REFERENCE_CANCEL_DELEGATE_PASS")
        app.buttons["referenceChoose"].tap()
        let browse=app.buttons["Browse"]
        if browse.waitForExistence(timeout:5)&&browse.isHittable&&browse.isEnabled{browse.tap()}
        if unique(app,"On My iPhone")==nil&&browse.isHittable&&browse.isEnabled{browse.tap()}
        try tap(app,"On My iPhone",types:[.cell])
        try tap(app,"OCF QA Fixture",types:[.cell])
        let deadline=Date().addingTimeInterval(45)
        var selected=false
        repeat {
            let cells=exactCells(app)
            if cells.count==1{cells[0].tap();selected=true;print("OCF_REFERENCE_EXACT_ENABLED_CELL_TOUCH");break}
            RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        }while Date()<deadline
        XCTAssertTrue(selected,"Reference exact enabled native WAV file cell required")
        let expected="Reference selected SHA verified with scope"
        let result=app.staticTexts["referenceResult"]
        var explicitConfirmed=false, alternateLabel=false
        let resultDeadline=Date().addingTimeInterval(70)
        let alternateAfter=Date().addingTimeInterval(8)
        repeat {
            if result.exists && result.label==expected {print("OCF_REFERENCE_SELECTED_DELEGATE_SCOPED_SHA_PASS");return}
            // A single file-cell tap was observed. Some native presentation
            // variants have an explicit confirmation; never guess one.
            if !explicitConfirmed,let open=unique(app,"Open",types:[.button]),
               open.elementType == .button,(unique(app,"OCF QA Fixture") != nil || !exactCells(app).isEmpty || unique(app,"Cancel",types:[.button]) != nil) {
                open.tap();explicitConfirmed=true;print("OCF_REFERENCE_NATIVE_OPEN_CONFIRMATION_TOUCH")
            }else if !alternateLabel,Date() >= alternateAfter,exactCells(app).count==1 {
                // Differential: activate the *actual nested native filename
                // control*, if one exists, versus the cell-center hit used by
                // OCF. No guessed coordinate, no double tap, no file injection.
                let labels=exactCells(app)[0].staticTexts.matching(NSPredicate(format:"label == %@ OR label == %@",stem,full))
                    .allElementsBoundByIndex.filter{$0.exists && $0.isHittable && $0.isEnabled}
                if labels.count==1{labels[0].tap();alternateLabel=true;print("OCF_REFERENCE_EXACT_NESTED_FILENAME_TOUCH")}
            }
            RunLoop.current.run(until:Date().addingTimeInterval(0.3))
        }while Date()<resultDeadline
        let known=["Reference waiting","Reference selected delegate","Reference selected delegate read failed",
                   "Reference selected SHA verified without additional scope","Reference unexpected selection"]
        print("OCF_REFERENCE_RESULT_KNOWN",known.map{result.exists && result.label==$0})
        print("OCF_REFERENCE_NATIVE_STATE",app.state.rawValue,["Cancel","Open","OCF QA Fixture",stem].map{unique(app,$0) != nil})
        XCTFail("Reference picker did not yield exact scoped SHA via native delegate")
    }
}
