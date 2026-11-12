import XCTest

final class CaptureFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var testSession = UUID().uuidString
    private var editor: XCUIElement {
        app.descendants(matching: .any).matching(identifier: "thoughtText").firstMatch
    }
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--test-session=\(testSession)", "-AppleLanguages", "(en)"]
        app.launch()
        if !editor.exists { app.buttons["newNote"].firstMatch.tap() }
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
    }

    func testEmptySaveAndCaptureWithNewTag() {
        XCTAssertFalse(app.buttons["saveNote"].isEnabled)
        editor.tap()
        editor.typeText("A quiet corner, a new idea.")
        app.buttons["finishTyping"].tap()
        app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        search.tap(); search.typeText("Inspiration")
        app.buttons["createTag"].tap()
        app.buttons["confirmTags"].tap()
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 3))
        screenshot("saved")
        app.buttons["finishCapture"].tap()
        XCTAssertTrue(app.staticTexts["A quiet corner, a new idea."].waitForExistence(timeout: 3))
        app.terminate()
        app.launch()
        app.buttons["newNote"].firstMatch.tap()
        XCTAssertTrue(app.buttons["exitEditor"].waitForExistence(timeout: 5))
        app.buttons["exitEditor"].tap()
        if app.buttons["showAllRecords"].exists { app.buttons["showAllRecords"].tap() }
        XCTAssertTrue(app.staticTexts["A quiet corner, a new idea."].waitForExistence(timeout: 3))
    }

    func testAllFourEntryPlansReachCaptureAndSave() {
        app.buttons["exitEditor"].tap()
        for plan in ["A1", "A2", "B", "C"] {
            let lab = app.buttons["entryLab"]
            for _ in 0..<4 where !lab.isHittable { app.swipeUp() }
            XCTAssertTrue(lab.waitForExistence(timeout: 4)); lab.tap()
            let picker = app.segmentedControls["entryPlanPicker"]
            XCTAssertTrue(picker.waitForExistence(timeout: 4))
            picker.buttons[plan].tap()
            switch plan {
            case "A1":
                let shot = app.buttons["entryA1Screenshot"]
                if !shot.isHittable { app.swipeUp() }
                shot.tap()
                let record = app.buttons["entryA1Record"]
                XCTAssertTrue(record.waitForExistence(timeout: 4)); if !record.isHittable { app.swipeUp() }; record.tap()
            case "A2":
                app.buttons["entryA2Widget"].tap()
                let shutter = app.buttons["entryA2Shutter"]
                if !shutter.isHittable { app.swipeUp() }; shutter.tap()
            case "B":
                XCTAssertTrue(app.staticTexts["1. 创建“记录灵感”快捷指令"].exists)
                let open = app.buttons["entryBOpen"]
                for _ in 0..<4 where !open.isHittable { app.swipeUp() }
                open.tap()
            default: app.buttons["entryCApp"].tap()
            }
            XCTAssertTrue(editor.waitForExistence(timeout: 5))
            if plan == "A1" || plan == "A2" { XCTAssertTrue(app.buttons["saveNote"].isEnabled) }
            else { XCTAssertFalse(app.buttons["saveNote"].isEnabled) }
            editor.tap(); editor.typeText("Entry plan \(plan)")
            app.buttons["finishTyping"].tap()
            screenshot("entry-\(plan)-before-save")
            app.buttons["saveNote"].tap()
            XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 5))
            screenshot("entry-\(plan)-saved")
            app.buttons["finishCapture"].tap()
        }
    }

    func testBackTapSetupAndCapture() {
        app.buttons["exitEditor"].tap()
        let lab = app.buttons["entryLab"]; for _ in 0..<4 where !lab.isHittable { app.swipeUp() }; lab.tap()
        let picker = app.segmentedControls["entryPlanPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 4))
        picker.buttons["B"].tap()
        XCTAssertTrue(app.staticTexts["1. 创建“记录灵感”快捷指令"].exists)
        XCTAssertFalse(app.buttons["entryBSwipe"].exists)
        let open = app.buttons["entryBOpen"]
        for _ in 0..<4 where !open.isHittable { app.swipeUp() }
        XCTAssertTrue(open.isHittable)
        screenshot("back-tap-setup")
        open.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap(); editor.typeText("Back tap capture")
        app.buttons["dismissKeyboard"].tap()
        let save = app.buttons["saveNote"]
        XCTAssertTrue(save.waitForExistence(timeout: 4))
        save.tap()
        XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 5))
        app.buttons["finishCapture"].tap()
        XCTAssertTrue(app.staticTexts["Back tap capture"].waitForExistence(timeout: 4))
    }

    func testExternalQuickCaptureResumesDraftAndPreservesEditing() {
        editor.tap(); editor.typeText("Keep my quick capture draft")
        app.buttons["exitEditor"].tap()
        app.buttons["保留草稿"].firstMatch.tap()
        XCTAssertTrue(app.buttons["resumeDraft"].waitForExistence(timeout: 4))
        XCUIDevice.shared.press(.home)
        app.open(URL(string: "thoughtmosaic://direct")!)
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Keep my quick capture draft")
        // Repeated system entry must not replace an in-progress note.
        app.open(URL(string: "thoughtmosaic://direct")!)
        let notice = app.buttons["知道了"]
        if notice.waitForExistence(timeout: 3) { notice.tap() }
        XCTAssertEqual(editor.value as? String, "Keep my quick capture draft")
    }

    func testDraftAndDiscard() {
        editor.tap(); editor.typeText("Keep this draft")
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["保留草稿"].waitForExistence(timeout: 3))
        screenshot("exit-confirmation")
        app.buttons["保留草稿"].firstMatch.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["resumeDraft"].waitForExistence(timeout: 3))
        screenshot("draft-library")
        app.buttons["resumeDraft"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, "Keep this draft")
        app.buttons["exitEditor"].tap()
        app.buttons["放弃记录"].tap()
        XCTAssertFalse(app.buttons["resumeDraft"].exists)
    }

    func testFigmaSampleAndTagSheet() {
        screenshot("empty-capture")
        app.buttons["exitEditor"].tap()
        app.swipeUp()
        app.buttons["sampleFlow"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        screenshot("figma-sample")
        app.buttons["addTags"].tap()
        XCTAssertTrue(app.textFields["tagSearch"].waitForExistence(timeout: 3))
        screenshot("tag-sheet")
        app.buttons["confirmTags"].tap()
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 3))
    }

    func testKeyboardDismissAndCancelExitKeepText() {
        editor.tap()
        editor.typeText("First line\nSecond line\nThird line")
        XCTAssertEqual(editor.value as? String, "First line\nSecond line\nThird line")
        XCTAssertTrue(app.buttons["finishTyping"].isHittable)
        XCTAssertTrue(app.buttons["dismissKeyboard"].isHittable)
        app.buttons["dismissKeyboard"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        editor.tap()
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["继续编辑"].waitForExistence(timeout: 3))
        app.buttons["继续编辑"].tap()
        XCTAssertEqual(editor.value as? String, "First line\nSecond line\nThird line")
        editor.typeText("\nStill here")
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 3))
        app.buttons["captureAgain"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["exitEditor"].isHittable)
        XCTAssertFalse(app.buttons["saveNote"].isEnabled)
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 3))
    }

    func testClearedDraftDoesNotComeBackOnExit() {
        editor.tap(); editor.typeText("Clear this draft")
        XCTAssertEqual(editor.value as? String, "Clear this draft")
        app.buttons["exitEditor"].tap()
        app.buttons["保留草稿"].firstMatch.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["resumeDraft"].waitForExistence(timeout: 3))
        app.buttons["resumeDraft"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.tap()
        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Clear this draft".count))
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["放弃记录"].waitForExistence(timeout: 3))
        app.buttons["放弃记录"].tap()
        XCTAssertFalse(app.buttons["resumeDraft"].exists)
    }

    func testCancelTagChangesAndReturnToSavedNote() {
        editor.tap(); editor.typeText("Keep saved text")
        XCTAssertEqual(editor.value as? String, "Keep saved text")
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 3))
        app.buttons["finishCapture"].tap()
        app.staticTexts["Keep saved text"].tap()
        app.buttons["editRecord"].tap()
        app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        search.tap(); search.typeText("Temporary")
        app.buttons["createTag"].tap()
        XCTAssertTrue(app.buttons["confirmTags"].isHittable)
        app.buttons["取消标签修改"].tap()
        XCTAssertFalse(app.buttons["Temporary"].exists)
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["保留草稿"].exists)
    }

    func testLongTextCanDismissKeyboardAndSave() {
        let text = (1...14).map { "Line \($0): an idea to keep." }.joined(separator: "\n")
        editor.tap(); editor.typeText(text)
        XCTAssertEqual(editor.value as? String, text)
        XCTAssertTrue(app.buttons["dismissKeyboard"].isHittable)
        app.buttons["dismissKeyboard"].tap()
        XCTAssertTrue(app.buttons["saveNote"].isHittable)
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.staticTexts["savedTitle"].waitForExistence(timeout: 3))
        app.buttons["finishCapture"].tap()
        app.terminate(); app.launch()
        app.buttons["查找"].firstMatch.tap()
        app.buttons["findList"].tap()
        let note = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'note-' ")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        note.tap()
        app.buttons["editRecord"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, text)
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
