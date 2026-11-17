import XCTest

final class WorkspaceFlowTests: XCTestCase {
    private var app:XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure=false;app=XCUIApplication()
        app.launchArguments=["--ui-testing","--wireframe-demo","--test-session=\(UUID().uuidString)","-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
    }
    private func shot(_ name:String) {let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)}
    func testHomeDraftsListKeepsMultipleDraftsAndSavesOnlySelected() {
        app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout:5))
        shot("drafts-empty")
        app.buttons["Back"].tap()
        for text in ["Draft one", "Draft two"] {
            XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"hittable == true"),object:app.buttons["newNote"])],timeout:5) == .completed)
            app.buttons["newNote"].tap()
            let editor=app.textViews["thoughtText"];XCTAssertTrue(editor.waitForExistence(timeout:5));editor.tap();editor.typeText(text)
            app.buttons["exitEditor"].tap();app.alerts.buttons["Keep draft"].firstMatch.tap()
        }
        app.terminate();app.launch()
        shot("home-drafts-entry")
        app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.buttons["Continue editing Draft one"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["Continue editing Draft two"].exists)
        shot("drafts-list")
        app.buttons["Continue editing Draft one"].tap()
        XCTAssertEqual(app.textViews["thoughtText"].value as? String,"Draft one")
        app.buttons["saveNote"].tap();app.buttons["saveNote"].tap()
        // Saving a new record returns home; the other draft remains in Drafts.
        XCTAssertTrue(app.buttons["homeDrafts"].waitForExistence(timeout:5))
        XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"hittable == true"),object:app.buttons["homeDrafts"])],timeout:5) == .completed)
        app.buttons["homeDrafts"].tap()
        XCTAssertTrue(app.buttons["Continue editing Draft two"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["Continue editing Draft one"].exists)
        app.buttons["Continue editing Draft two"].tap()
        app.buttons["exitEditor"].tap();app.alerts.buttons["Discard record"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["No drafts yet"].waitForExistence(timeout:5))
    }
    func testProfileOverviewRoutesAndEditSaveReturnsToBoard() {
        app.buttons["tab-profile"].tap()
        let overview = app.buttons["Record overview"].firstMatch
        if !overview.isHittable { app.swipeUp() }
        overview.tap()
        let all = app.buttons["View all records"]
        for _ in 0..<3 { if all.isHittable { break }; app.scrollViews.firstMatch.swipeUp() }
        all.tap()
        XCTAssertTrue(app.buttons["tab-find"].waitForExistence(timeout:5))
        app.buttons["findList"].tap()
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5))
        app.buttons["Back"].firstMatch.tap()
        app.buttons["tab-boards"].tap()
        app.staticTexts["Visual style exploration"].tap()
        app.buttons["Graduation show poster"].firstMatch.tap()
        app.buttons["editRecord"].tap()
        let title = app.textFields["noteTitle"]
        title.tap(); title.typeText(" revised")
        app.buttons["saveNote"].tap(); app.buttons["saveNote"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5))
        shot("edited-record-stays-in-detail")
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Add post"].waitForExistence(timeout:5))
    }
    func testBoardSearchClosesAndTrashTapCanRestore() {
        app.buttons["tab-boards"].tap()
        app.buttons["Search boards"].tap()
        let search = app.textFields["Search boards"]
        search.tap(); search.typeText("no matching board")
        XCTAssertFalse(app.staticTexts["Visual style exploration"].exists)
        app.buttons["Close board search"].tap()
        XCTAssertTrue(app.staticTexts["Visual style exploration"].waitForExistence(timeout:5))
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
        let note = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch
        note.press(forDuration:1)
        app.buttons["Delete record"].firstMatch.tap()
        app.alerts.buttons["Delete record"].tap()
        app.buttons["tab-profile"].tap()
        let trash = app.buttons["Recently deleted"].firstMatch
        if !trash.isHittable { app.swipeUp() }
        trash.tap()
        app.buttons["Select Graduation show poster"].tap()
        shot("trash-tap-reveals-restore")
        app.buttons["Restore selected (1)"].tap()
        XCTAssertTrue(app.staticTexts["No deleted records"].waitForExistence(timeout:5))
        app.buttons["Back"].firstMatch.tap()
        app.buttons["tab-find"].tap(); app.buttons["findList"].tap()
        XCTAssertTrue(note.waitForExistence(timeout:5))
    }
    func testHomeOverviewOpensClosesAndHandsOffEditing() {
        func waitForDrawer() {
            let drawer = app.descendants(matching:.any)["overviewDrawer"].firstMatch
            XCTAssertTrue(drawer.waitForExistence(timeout:5))
            let settled = XCTNSPredicateExpectation(predicate:NSPredicate { _, _ in
                abs(drawer.frame.minX - self.app.frame.minX) < 1
            },object:drawer)
            XCTAssertEqual(XCTWaiter.wait(for:[settled],timeout:4),.completed)
        }
        let overview = app.buttons["homeOverview"]
        XCTAssertTrue(overview.waitForExistence(timeout:10))
        XCTAssertTrue(overview.isHittable)
        app.buttons["homeSettings"].tap()
        XCTAssertTrue(app.staticTexts["Data and privacy"].waitForExistence(timeout:5))
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(overview.waitForExistence(timeout:5))
        shot("overview-home-entry")
        overview.tap()
        XCTAssertTrue(app.staticTexts["Pull up for full statistics"].waitForExistence(timeout:5))
        shot("overview-bottom-summary")
        let title = app.staticTexts["Record overview"].firstMatch
        // Drag the sheet header itself, rather than scrolling the statistics.
        title.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
            .press(forDuration:0.1,thenDragTo:title.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).withOffset(CGVector(dx:0,dy:-350)))
        XCTAssertTrue(app.staticTexts["Monthly record trend"].waitForExistence(timeout:5))
        shot("overview-bottom-full")
        app.buttons["resizeBottomOverview"].tap()
        XCTAssertTrue(app.staticTexts["Pull up for full statistics"].waitForExistence(timeout:5))
        app.buttons["tryLeftOverview"].tap()
        XCTAssertTrue(app.staticTexts["Monthly record trend"].waitForExistence(timeout:5))
        waitForDrawer()
        shot("overview-drawer")
        app.buttons["tryBottomOverview"].tap()
        XCTAssertTrue(app.staticTexts["Pull up for full statistics"].waitForExistence(timeout:5))
        app.buttons["tryLeftOverview"].tap()
        waitForDrawer()
        XCTAssertTrue(app.buttons["closeHomeOverview"].waitForExistence(timeout:5))
        app.buttons["closeHomeOverview"].tap()
        XCTAssertTrue(overview.waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["newNote"].isHittable)
        overview.tap()
        app.buttons["tryLeftOverview"].tap()
        waitForDrawer()
        // The drawer must dismiss horizontally without changing the home tab.
        app.descendants(matching: .any)["overviewDrawer"].firstMatch.swipeLeft()
        XCTAssertTrue(overview.waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["closeHomeOverview"].exists)
        overview.tap()
        app.buttons["tryLeftOverview"].tap()
        // Target the exposed app strip, not the Duo simulator's system rail.
        let drawer = app.descendants(matching: .any)["overviewDrawer"].firstMatch
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            abs(drawer.frame.minX - self.app.frame.minX) < 1
        }, object: drawer)
        XCTAssertEqual(XCTWaiter.wait(for:[settled],timeout:4), .completed)
        drawer.coordinate(withNormalizedOffset: CGVector(dx:1,dy:0.5)).withOffset(CGVector(dx:16,dy:0)).tap()
        XCTAssertTrue(app.buttons["closeHomeOverview"].waitForNonExistence(timeout:4))
        overview.tap()
        app.buttons["resizeBottomOverview"].tap()
        let all = app.buttons["View all records"]
        for _ in 0..<3 { if all.isHittable { break }; app.scrollViews.firstMatch.swipeUp() }
        all.tap()
        XCTAssertFalse(app.buttons["closeHomeOverview"].exists)
        app.buttons["findList"].tap()
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        app.buttons["editRecord"].tap()
        XCTAssertTrue(app.buttons["exitEditor"].waitForExistence(timeout:5))
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5))
    }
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
        shot("tag-record-list")
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'tag-record-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5))
        app.buttons["Back"].firstMatch.tap(); app.buttons["Back"].firstMatch.tap()
        app.buttons["editHomeTags"].tap()
        shot("home-tag-picker")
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
