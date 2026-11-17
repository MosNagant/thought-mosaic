import XCTest

final class WorkspaceFlowTests: XCTestCase {
    private var app:XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure=false;app=XCUIApplication()
        app.launchArguments=["--ui-testing","--wireframe-demo","--test-session=\(UUID().uuidString)","-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
    }
    private func shot(_ name:String) {let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)}
    func testOriginalPagesAndBoardReturnRoute() {
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout:10));shot("wireframe-record")
        app.buttons["tab-find"].tap();XCTAssertTrue(app.buttons["tag-group-Poster"].exists);shot("wireframe-find")
        app.buttons["tab-boards"].tap();shot("wireframe-boards")
        app.staticTexts["Visual style exploration"].tap()
        XCTAssertTrue(app.buttons["Add post"].waitForExistence(timeout:5));shot("wireframe-canvas")
        app.buttons["Graduation show poster"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5));shot("wireframe-detail")
        app.buttons["editRecord"].tap();app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:4))
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Add post"].waitForExistence(timeout:4))
    }
    func testHomeTagsSelectionPersistsAndRecordsOpen() {
        XCTAssertTrue(app.buttons["home-tag-Poster"].waitForExistence(timeout:10))
        app.buttons["home-tag-Poster"].tap()
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'tag-record-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5))
        app.buttons["Back"].firstMatch.tap(); app.buttons["Back"].firstMatch.tap()
        app.buttons["editHomeTags"].tap()
        app.buttons["home-select-Poster"].tap()
        app.buttons["saveHomeTags"].tap()
        XCTAssertFalse(app.buttons["home-tag-Poster"].exists)
        app.terminate();app.launch()
        XCTAssertTrue(app.buttons["editHomeTags"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["home-tag-Poster"].exists)
        app.buttons["allHomeTags"].tap()
        XCTAssertTrue(app.buttons["Poster, 4 records"].exists)
        shot("home-all-tags")
    }
    func testFavoritePersists() {
        app.buttons["tab-find"].tap();app.buttons["findList"].tap();app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        app.buttons["favoriteRecord"].tap();XCTAssertEqual(app.buttons["favoriteRecord"].label,"Remove favorite")
        app.terminate();app.launch();app.buttons["tab-find"].tap();app.buttons["findList"].tap();app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        XCTAssertEqual(app.buttons["favoriteRecord"].label,"Remove favorite")
    }
    func testProfileAndPrivacyScreens() {
        app.buttons["tab-profile"].tap();XCTAssertTrue(app.staticTexts["Liu Luyao"].exists);shot("wireframe-profile")
        app.buttons["editProfileLink"].firstMatch.tap()
        XCTAssertTrue(app.buttons["saveProfile"].waitForExistence(timeout:4));shot("wireframe-edit-profile")
        app.buttons["Back"].firstMatch.tap();app.swipeUp();app.buttons["Data and privacy"].firstMatch.tap()
        XCTAssertTrue(app.buttons["exportBackup"].waitForExistence(timeout:4));shot("wireframe-privacy")
    }
    func testStructuredEditorPersists() {
        app.buttons["newNote"].tap();let title=app.textFields["noteTitle"];title.tap();title.typeText("Project sketch")
        app.buttons["dismissKeyboard"].tap();app.buttons["addChecklist"].tap()
        let item=app.textFields["checklist-0"];if !item.isHittable {app.scrollViews["captureScroll"].swipeUp()};item.tap();item.typeText("Buy paint")
        app.buttons["dismissKeyboard"].tap();app.buttons["saveNote"].tap();app.buttons["saveNote"].tap()
        app.terminate();app.launch();app.buttons["tab-find"].tap();app.buttons["findList"].tap();app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Project sketch")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Buy paint"].waitForExistence(timeout:4))
    }
}
