import XCTest

final class CaptureFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var editor: XCUIElement { app.textViews["thoughtText"] }
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.buttons["newNote"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
    }
    private func saveAndFind() {
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.buttons["addTags"].waitForExistence(timeout: 4))
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
    }
    func testTwoStepSaveTagAndPersistence() {
        XCTAssertFalse(app.buttons["saveNote"].isEnabled)
        editor.tap(); editor.typeText("A quiet corner, a new idea.")
        app.buttons["saveNote"].tap()
        app.buttons["addTags"].tap()
        let search = app.textFields["tagSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5)); search.tap(); search.typeText("Inspiration")
        app.buttons["createTag"].tap(); app.buttons["confirmTags"].tap()
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 4))
        app.terminate(); app.launch()
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'note-' AND label CONTAINS %@", "A quiet corner, a new idea.")).firstMatch.waitForExistence(timeout: 4))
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
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' ")).firstMatch.tap()
        app.buttons["editRecord"].tap()
        XCTAssertEqual(editor.value as? String,text)
    }
    func testEditExitReturnsToDetailWithoutChangingRecord() {
        editor.tap(); editor.typeText("Keep saved text"); saveAndFind()
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' ")).firstMatch.tap(); app.buttons["editRecord"].tap()
        XCTAssertEqual(editor.value as? String,"Keep saved text")
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.alerts.firstMatch.exists)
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
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' ")).firstMatch.tap()
        app.buttons["editRecord"].tap();XCTAssertEqual(editor.value as? String,text)
    }
}
