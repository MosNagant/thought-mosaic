import XCTest

final class CaptureFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var editor: XCUIElement { app.textViews["thoughtText"] }
    private func saveAndDismissConfirmation(file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["saveNote"].tap()
        if app.descendants(matching: .any)["imageTagReview"].firstMatch.waitForExistence(timeout: 1) {
            app.buttons["saveNote"].tap()
        }
        let done = app.buttons["saveConfirmationDone"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "Saving should confirm success before navigation continues", file: file, line: line)
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 4), file: file, line: line)
    }
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.buttons["newNote"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
    }
    private func saveAndFind() {
        saveAndDismissConfirmation()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
    }
    func testInlineTagsOneStepSaveAndPersistence() {
        XCTAssertFalse(app.buttons["saveNote"].isEnabled)
        editor.tap(); editor.typeText("A quiet corner, a new idea.")
        app.buttons["dismissKeyboard"].tap()
        app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5)); search.tap(); search.typeText("Inspiration")
        app.buttons["createTag"].tap()
        app.alerts.buttons["Create tag"].firstMatch.tap(); app.buttons["confirmTags"].tap()
        saveAndDismissConfirmation()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.terminate(); app.launch()
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'note-' AND label CONTAINS %@", "A quiet corner, a new idea.")).firstMatch.waitForExistence(timeout: 4))
    }
    func testLongTagStaysWithinSheetAndPersistsAfterSelection() {
        let longTag = "城市街角海报观察与色彩排版视觉灵感设计素材记录集"
        let recordText = "A collection of street poster observations"
        editor.tap(); editor.typeText(recordText)
        app.buttons["dismissKeyboard"].tap(); app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText(longTag)
        XCTAssertEqual(search.value as? String, longTag)
        app.buttons["createTag"].tap(); app.alerts.buttons["Create tag"].firstMatch.tap()
        let chip = app.buttons["tagOption-" + longTag]
        let options = app.scrollViews["tagOptionsScroll"]
        XCTAssertTrue(options.waitForExistence(timeout: 4))
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        XCTAssertEqual(chip.label, longTag, "Truncating the chip must preserve its full accessible name")
        XCTAssertTrue(chip.isSelected)
        XCTAssertTrue(chip.isHittable)
        XCTAssertGreaterThanOrEqual(chip.frame.minX, options.frame.minX - 1)
        XCTAssertLessThanOrEqual(chip.frame.maxX, options.frame.maxX + 1, "A selected long tag must remain inside the sheet content")
        capture("phone-long-tag-selected")
        app.buttons["confirmTags"].tap(); saveAndDismissConfirmation()

        app.terminate(); app.launch()
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
        let record = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'note-' AND label CONTAINS %@", recordText)).firstMatch
        XCTAssertTrue(record.waitForExistence(timeout: 4)); record.tap()
        app.buttons["editRecord"].tap(); app.buttons["addTags"].tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        XCTAssertTrue(chip.isSelected, "The complete tag must survive saving and relaunching")
        chip.tap()
        XCTAssertFalse(chip.isSelected)
        XCTAssertTrue(chip.isHittable)
        XCTAssertGreaterThanOrEqual(chip.frame.minX, options.frame.minX - 1)
        XCTAssertLessThanOrEqual(chip.frame.maxX, options.frame.maxX + 1, "An unselected long tag must remain inside the sheet content")
        chip.tap(); XCTAssertTrue(chip.isSelected)
        app.buttons["confirmTags"].tap(); saveAndDismissConfirmation()
        app.buttons["editRecord"].tap(); app.buttons["addTags"].tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 4))
        XCTAssertTrue(chip.isSelected, "Reselecting the tag must be saved without shortening its value")
        XCTAssertEqual(chip.label, longTag)
    }
    func testDraftDiscardAndReturnToRecord() {
        editor.tap(); editor.typeText("Keep this draft")
        app.buttons["exitEditor"].tap(); app.alerts.buttons["Keep draft"].firstMatch.tap()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.buttons["homeDrafts"].tap()
        app.buttons["Continue editing Keep this draft"].tap()
        XCTAssertEqual(editor.value as? String,"Keep this draft")
        app.buttons["exitEditor"].tap(); app.alerts.buttons["Discard record"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout:4))
    }
    func testKeyboardAndCancelExitPreserveText() {
        let text="First line\nSecond line\nThird line"
        editor.tap(); editor.typeText(text)
        app.buttons["dismissKeyboard"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 4))
        editor.tap(); app.buttons["exitEditor"].tap(); app.alerts.buttons["Keep editing"].firstMatch.tap()
        XCTAssertEqual(editor.value as? String,text)
        saveAndFind()
        app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' ")).firstMatch.tap()
        app.buttons["editRecord"].tap()
        XCTAssertEqual(editor.value as? String,text)
    }
    func testSoftwareKeyboardKeepsSaveAndDismissReachable() throws {
        editor.tap(); editor.typeText("A phone keyboard layout check")
        let keyboard = app.keyboards.firstMatch
        let visibleKeyboard = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard keyboard.exists else { return false }
            let frame = keyboard.frame, appFrame = self.app.frame
            let intersection = frame.intersection(appFrame)
            return frame.minY >= appFrame.minY && frame.minY < appFrame.maxY
                && !intersection.isNull && intersection.height > 100
        }, object: keyboard)
        guard XCTWaiter.wait(for: [visibleKeyboard], timeout: 5) == .completed else {
            throw XCTSkip("Enable the Simulator's software keyboard for this layout check; no keyboard with more than 100 pt of visible height was found. An offscreen accessibility element does not qualify.")
        }
        let save = app.buttons["saveNote"]
        let dismiss = app.buttons["dismissKeyboard"]
        XCTAssertTrue(save.isHittable)
        XCTAssertTrue(dismiss.isHittable)
        XCTAssertLessThanOrEqual(save.frame.maxY, keyboard.frame.minY)
        XCTAssertLessThanOrEqual(dismiss.frame.maxY, keyboard.frame.minY)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "phone-software-keyboard"; screenshot.lifetime = .keepAlways; add(screenshot)
        dismiss.tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 4))
        XCTAssertEqual(editor.value as? String, "A phone keyboard layout check")
        saveAndDismissConfirmation()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
    }
    func testEditExitReturnsToDetailWithoutChangingRecord() {
        editor.tap(); editor.typeText("Keep saved text"); saveAndFind()
        app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' ")).firstMatch.tap(); app.buttons["editRecord"].tap()
        XCTAssertEqual(editor.value as? String,"Keep saved text")
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        app.buttons["editRecord"].tap(); editor.tap(); editor.typeText(" revised")
        saveAndDismissConfirmation()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["newNote"].exists)
        app.buttons["editRecord"].tap()
        XCTAssertTrue((editor.value as? String)?.contains("revised") == true)
    }
    func testExternalQuickCaptureResumesDraft() {
        editor.tap(); editor.typeText("Keep my quick capture draft")
        app.buttons["exitEditor"].tap(); app.alerts.buttons["Keep draft"].firstMatch.tap()
        XCUIDevice.shared.press(.home); app.open(URL(string:"thoughtmosaic://direct")!)
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String,"Keep my quick capture draft")
        app.open(URL(string:"thoughtmosaic://direct")!)
        if app.alerts.buttons["OK"].waitForExistence(timeout:3) {app.alerts.buttons["OK"].tap()}
        XCTAssertEqual(editor.value as? String,"Keep my quick capture draft")
    }
    func testLongTextSurvivesSaveAndRelaunch() {
        let text=(1...14).map {"Line \($0): an idea to keep."}.joined(separator:"\n")
        editor.tap();editor.typeText(text);app.buttons["dismissKeyboard"].tap();saveAndFind()
        app.terminate();app.launch();app.buttons["tab-find"].tap();app.buttons["findList"].tap()
        app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' ")).firstMatch.tap()
        app.buttons["editRecord"].tap();XCTAssertEqual(editor.value as? String,text)
    }
    func testAutomaticDraftRecoveryAfterRelaunchAndDiscard() {
        editor.tap(); editor.typeText("Recovered without an explicit draft action")
        // Background flush covers leaving the app before the debounce has elapsed.
        XCUIDevice.shared.press(.home)
        app.terminate(); app.launch()
        app.buttons["homeDrafts"].tap()
        app.buttons["Continue editing Recovered without an explicit draft action"].tap()
        XCTAssertEqual(editor.value as? String, "Recovered without an explicit draft action")
        app.buttons["exitEditor"].tap(); app.alerts.buttons["Discard record"].tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout: 4))
        app.terminate(); app.launch(); app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout: 4))
    }
    func testDoneResolvesUncommittedTagWithoutLosingIt() {
        editor.tap(); editor.typeText("Tag resolution record")
        app.buttons["dismissKeyboard"].tap(); app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        search.tap(); search.typeText("Poster")
        app.buttons["confirmTags"].tap()
        XCTAssertTrue(app.alerts["New tag"].waitForExistence(timeout: 4))
        app.alerts.buttons["Cancel"].tap()
        XCTAssertEqual(search.value as? String, "Poster")
        app.buttons["confirmTags"].tap(); app.alerts.buttons["Create tag"].firstMatch.tap()
        XCTAssertTrue(app.buttons["addTags"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Poster"].exists)
        app.buttons["addTags"].tap()
        search.tap(); search.typeText("poster")
        app.buttons["confirmTags"].tap()
        XCTAssertTrue(app.buttons["addTags"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.alerts["New tag"].exists)
        saveAndDismissConfirmation()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout: 4))
    }

    func testFinalEditorAndTagPresentation() {
        let title = app.textFields["noteTitle"]
        title.tap(); title.typeText("A poster in two colors")
        editor.tap(); editor.typeText("A bus stop poster used just two colors. The empty space made the headline stand out.")
        app.buttons["dismissKeyboard"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 4))
        capture("final-text-editor")
        app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        search.tap(); search.typeText("Poster"); app.buttons["createTag"].tap()
        app.alerts.buttons["Create tag"].firstMatch.tap()
        app.buttons["confirmTags"].tap(); app.buttons["addTags"].tap()
        XCTAssertTrue(app.staticTexts["Available tags"].waitForExistence(timeout: 4))
        capture("final-selected-tags")
        app.buttons["confirmTags"].tap(); saveAndDismissConfirmation()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout: 4))
        capture("saved-record-clears-draft")
    }
    func testQuickCaptureWaitsForSaveConfirmation() {
        editor.tap(); editor.typeText("Keep the save confirmation visible")
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["imageTagReview"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["saveNote"].tap()
        let done = app.buttons["saveConfirmationDone"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        // XCUIApplication.open launches a clean instance. The system URL API
        // delivers this shortcut to the running app, preserving its modal state.
        XCUIDevice.shared.system.open(URL(string: "thoughtmosaic://direct")!)
        XCTAssertTrue(done.waitForExistence(timeout: 4))
        XCTAssertTrue(done.isHittable)
        XCTAssertFalse(editor.exists)
        done.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "")
        XCTAssertFalse(done.exists)
    }

    func testTablePresetSurvivesDraftRecoveryAndSave() {
        let title = app.textFields["noteTitle"]
        title.tap(); title.typeText("Table study")
        app.buttons["addTable"].tap()
        XCTAssertTrue(app.buttons["confirmInsertTable"].waitForExistence(timeout: 4))
        app.buttons["tableSize-3-4"].tap()
        capture("hifi-insert-table-3-by-4")
        app.buttons["confirmInsertTable"].tap()
        let first = app.textFields["cell-0-0"], last = app.textFields["cell-2-3"]
        XCTAssertTrue(first.waitForExistence(timeout: 4))
        first.tap(); first.typeText("Palette A")
        app.buttons["dismissKeyboard"].tap()
        app.scrollViews["noteTable"].swipeLeft()
        if !last.isHittable { app.scrollViews["captureScroll"].swipeUp() }
        last.tap(); last.typeText("Next step")
        app.buttons["dismissKeyboard"].tap()
        capture("hifi-filled-table")

        // Leaving immediately exercises the background draft flush, not a timed autosave wait.
        XCUIDevice.shared.press(.home)
        app.terminate(); app.launch(); app.buttons["homeDrafts"].tap()
        app.buttons["Continue editing Table study"].tap()
        XCTAssertEqual(first.value as? String, "Palette A")
        app.scrollViews["noteTable"].swipeLeft()
        XCTAssertEqual(last.value as? String, "Next step")
        XCTAssertFalse(app.textFields["cell-3-0"].exists)
        saveAndDismissConfirmation()
        app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout: 4))
        app.buttons["Back"].firstMatch.tap()

        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Table study")).firstMatch.tap()
        app.buttons["editRecord"].tap()
        XCTAssertEqual(first.value as? String, "Palette A")
        app.scrollViews["noteTable"].swipeLeft()
        XCTAssertEqual(last.value as? String, "Next step")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

}
