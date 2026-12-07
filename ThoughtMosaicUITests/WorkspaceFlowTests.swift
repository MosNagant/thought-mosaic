import XCTest
import UIKit

final class WorkspaceFlowTests: XCTestCase {
    private var app:XCUIApplication!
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
        continueAfterFailure=false;app=XCUIApplication()
        app.launchArguments=["--ui-testing","--wireframe-demo","--test-session=\(UUID().uuidString)","-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
    }
    private func shot(_ name:String) {let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)}
    func testRecordHomeFitsAboveNavigationWithoutScrolling() {
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 5))
        let navigation = app.buttons["tab-record"]
        XCTAssertTrue(navigation.exists)
        for identifier in ["homeOverview", "homeDrafts", "homeSettings", "newNote", "home-tag-Poster", "home-tag-Colors", "home-tag-Shows", "home-tag-Typography", "home-tag-Photography", "home-tag-Sketches", "allHomeTags", "editHomeTags"] {
            let control = app.buttons[identifier]
            XCTAssertTrue(control.isHittable, "\(identifier) should be visible without scrolling")
            XCTAssertGreaterThanOrEqual(control.frame.height, 44, "Keep touch targets usable while fitting the artwork")
            XCTAssertGreaterThanOrEqual(control.frame.minX, app.frame.minX - 1)
            XCTAssertLessThanOrEqual(control.frame.maxX, app.frame.maxX + 1)
            XCTAssertLessThanOrEqual(control.frame.maxY, navigation.frame.minY, "\(identifier) must not be covered by the bottom navigation")
        }
        shot("record2-home-no-scroll")
    }
    func testImageReviewBackTagsAndSavePreserveRecord() {
        let originalCount = app.buttons["home-tag-Poster"].label
        app.buttons["newNote"].press(forDuration: 1)
        app.buttons["Try the Figma example"].tap()
        let editor = app.textViews["thoughtText"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let originalText = editor.value as? String
        app.textFields["noteTitle"].tap()
        app.textFields["noteTitle"].typeText("Image review regression")
        app.buttons["saveNote"].tap()
        let review = app.descendants(matching: .any)["imageTagReview"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        XCTAssertTrue(app.buttons["saveNote"].isHittable)
        XCTAssertFalse(app.buttons["saveConfirmationDone"].exists, "Image Save first reviews the tags without publishing")
        shot("record2-image-review")
        let inlineTag = app.buttons["review-tag-Street observation"]
        XCTAssertTrue(inlineTag.isSelected)
        inlineTag.tap(); XCTAssertFalse(inlineTag.isSelected)
        inlineTag.tap(); XCTAssertTrue(inlineTag.isSelected)
        app.buttons["exitEditor"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 4))
        XCTAssertEqual(editor.value as? String, originalText)
        XCTAssertEqual(app.textFields["noteTitle"].value as? String, "Image review regression")
        app.buttons["saveNote"].tap()
        XCTAssertTrue(review.waitForExistence(timeout: 4))
        app.buttons["addTags"].tap()
        app.buttons["tagOption-Poster"].tap()
        app.buttons["confirmTags"].tap()
        XCTAssertTrue(review.waitForExistence(timeout: 4))
        app.buttons["quickCreateTag"].tap()
        app.alerts.textFields.firstMatch.typeText("Review tag")
        app.alerts.buttons["Create tag"].tap()
        XCTAssertTrue(app.buttons["saveNote"].isHittable)
        shot("record2-image-review-new-tag")
        app.buttons["saveNote"].tap()
        XCTAssertTrue(app.buttons["saveConfirmationDone"].waitForExistence(timeout: 5))
        shot("record2-image-saved")
        app.buttons["saveConfirmationDone"].tap()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.buttons["home-tag-Poster"].label, originalCount, "The selected home tag count updates after saving")
        app.buttons["home-tag-Poster"].tap()
        app.staticTexts["Image review regression"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 5))
        app.buttons["editRecord"].tap()
        app.buttons["addTags"].tap()
        XCTAssertTrue(app.buttons["tagOption-Review tag"].isSelected)
        XCTAssertTrue(app.buttons["tagOption-Poster"].isSelected)
    }
    func testAccessibilityHomeKeepsEveryTagReachable() {
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        testHomeTagsStayReachableAtDeviceSize()
    }
    func testHomeTagsStayReachableAtDeviceSize() {
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 5))
        shot("device-home-initial")
        for tag in ["Poster", "Colors", "Shows", "Typography", "Photography", "Sketches"] {
            let tile = app.buttons["home-tag-\(tag)"]
            revealHomeFooter(tile)
            XCTAssertGreaterThanOrEqual(tile.frame.minX, app.frame.minX - 1)
            XCTAssertLessThanOrEqual(tile.frame.maxX, app.frame.maxX + 1)
            tile.tap()
            XCTAssertTrue(app.buttons["tagNewNote"].waitForExistence(timeout: 5), "The tag must open its records rather than the navigation beneath it")
            app.buttons["Back"].firstMatch.tap()
        }
        let edit = app.buttons["editHomeTags"]
        revealHomeFooter(edit); edit.tap()
        XCTAssertTrue(app.buttons["saveHomeTags"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        shot("device-home-footer")
    }
    func testTabletLandscapeKeepsPrimaryFlowsReachable() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else {
            throw XCTSkip("Landscape adaptation is for iPad; phone portrait remains the supported orientation")
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in self.app.frame.width > self.app.frame.height },object:app)],timeout:5) == .completed)
        testHomeTagsStayReachableAtDeviceSize()
        app.terminate(); app.launch()
        testHighFidelityScreensKeepPrimaryActionsReachable()
    }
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
        saveAndDismissConfirmation()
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
        revealHomeFooter(overview)
        overview.tap()
        let all = app.buttons["View all records"]
        for _ in 0..<3 { if all.isHittable { break }; app.scrollViews.firstMatch.swipeUp() }
        all.tap()
        XCTAssertTrue(app.buttons["tab-find"].waitForExistence(timeout:5))
        app.buttons["findList"].tap()
        app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout:5))
        app.buttons["Back"].firstMatch.tap()
        app.buttons["tab-boards"].tap()
        app.staticTexts["Visual style exploration"].tap()
        app.buttons["Graduation show poster"].firstMatch.tap()
        app.buttons["editRecord"].tap()
        let title = app.textFields["noteTitle"]
        title.tap(); title.typeText(" revised")
        saveAndDismissConfirmation()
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
        let note = app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch
        note.press(forDuration:1)
        app.buttons["Delete record"].firstMatch.tap()
        app.alerts.buttons["Delete record"].tap()
        app.buttons["tab-profile"].tap()
        let trash = app.buttons["Recently deleted"].firstMatch
        revealHomeFooter(trash)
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
        let overview = app.buttons["homeOverview"]
        func openDrawer() {
            overview.tap()
            let drawer = app.descendants(matching: .any)["overviewDrawer"].firstMatch
            XCTAssertTrue(drawer.waitForExistence(timeout: 5))
            let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in abs(drawer.frame.minX - self.app.frame.minX) < 1 }, object: drawer)
            XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 4), .completed)
        }
        XCTAssertTrue(overview.waitForExistence(timeout: 10))
        app.buttons["homeSettings"].tap()
        XCTAssertTrue(app.staticTexts["Data and privacy"].waitForExistence(timeout: 5))
        app.buttons["Back"].firstMatch.tap()
        shot("final-home"); openDrawer(); shot("final-overview-drawer")
        XCTAssertTrue(app.staticTexts["Daily activity"].exists)
        app.buttons["closeHomeOverview"].tap()
        XCTAssertTrue(app.buttons["closeHomeOverview"].waitForNonExistence(timeout: 4))
        openDrawer()
        let drawer = app.descendants(matching: .any)["overviewDrawer"].firstMatch
        drawer.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: 16, dy: 0)).tap()
        XCTAssertTrue(app.buttons["closeHomeOverview"].waitForNonExistence(timeout: 4))
        openDrawer(); drawer.swipeLeft()
        XCTAssertTrue(app.buttons["closeHomeOverview"].waitForNonExistence(timeout: 4))
        openDrawer(); app.buttons["overviewTrends"].tap()
        XCTAssertTrue(app.staticTexts["Monthly record trend"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["closeHomeOverview"].exists)
        app.buttons["Back"].firstMatch.tap()
        openDrawer(); app.buttons["overviewRecent"].tap()
        XCTAssertTrue(app.staticTexts["Last 7 days"].waitForExistence(timeout: 5))
        app.staticTexts["A quieter bus stop"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 5))
        app.buttons["editRecord"].tap(); app.buttons["exitEditor"].tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 5))
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Last 7 days"].waitForExistence(timeout: 5))
        app.buttons["Back"].firstMatch.tap()
        openDrawer(); app.buttons["overviewAllRecords"].tap()
        XCTAssertTrue(app.buttons["findList"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["closeHomeOverview"].exists)
    }
    func testUntaggedDeleteUndoKeepsListAndCounts() {
        app.buttons["tab-find"].tap()
        let group = app.buttons["tag-group-Untagged"]
        XCTAssertTrue(group.waitForExistence(timeout: 5)); shot("final-find-groups")
        group.tap()
        XCTAssertTrue(app.staticTexts["4 records"].exists); shot("final-untagged-list")
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'untagged-note-' AND label CONTAINS %@", "A quieter bus stop")).firstMatch
        first.tap()
        XCTAssertFalse(app.descendants(matching: .any)["recordMaterials"].exists)
        XCTAssertTrue(app.buttons["editRecord"].isHittable); shot("final-text-detail")
        app.buttons["recordActions"].tap(); shot("final-record-actions")
        app.buttons["Delete record"].firstMatch.tap(); app.alerts.buttons["Delete record"].tap()
        XCTAssertTrue(app.buttons["undoDeleteRecord"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3 records"].exists)
        XCTAssertFalse(first.exists); shot("final-untagged-delete-undo")
        app.buttons["undoDeleteRecord"].tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["4 records"].exists)
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(group.waitForExistence(timeout: 5))
    }
    func testAddToBoardRequiresChoiceAndReturnsToOriginalList() {
        app.buttons["tab-find"].tap(); app.buttons["tag-group-Untagged"].tap()
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'untagged-note-' AND label CONTAINS %@", "A quieter bus stop")).firstMatch.tap()
        app.buttons["recordActions"].tap(); app.buttons["addToBoard"].tap()
        let confirm = app.buttons["confirmAddToBoard"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5)); XCTAssertFalse(confirm.isEnabled)
        shot("final-board-picker")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'select-board-' AND label CONTAINS %@", "Visual style exploration")).firstMatch.tap()
        XCTAssertTrue(confirm.isEnabled); shot("final-board-selected"); confirm.tap()
        XCTAssertTrue(app.buttons["finishAddToBoard"].waitForExistence(timeout: 5)); shot("final-board-confirmation")
        app.buttons["finishAddToBoard"].tap()
        XCTAssertTrue(app.staticTexts["4 records"].waitForExistence(timeout: 5))
        app.buttons["tab-boards"].tap(); app.staticTexts["Visual style exploration"].tap()
        let newCard = app.buttons["A quieter bus stop"]
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '6 items'")).firstMatch.exists)
        for _ in 0..<5 { if newCard.isHittable { break }; app.scrollViews["boardScroll"].swipeUp() }
        XCTAssertTrue(newCard.exists)
        newCard.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 5))
        app.buttons["Back"].firstMatch.tap()
        let oldCard = app.buttons["Stage lighting study"]
        for _ in 0..<4 { if oldCard.isHittable { break }; app.scrollViews.firstMatch.swipeDown() }
        oldCard.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 5))
    }
    func testDateRangeApplyAndCancelKeepSelectedTag() {
        app.buttons["tab-find"].tap(); app.buttons["tag-group-Shows"].tap()
        let note = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Stage lighting study")).firstMatch
        XCTAssertTrue(note.exists)
        app.buttons["findFilter"].tap(); app.buttons["chooseDateRange"].tap(); app.buttons["dateRange-Today"].tap(); app.buttons["Cancel"].tap(); app.buttons["Close filters"].tap()
        XCTAssertTrue(note.exists)
        app.buttons["findFilter"].tap(); shot("final-filter-records"); app.buttons["chooseDateRange"].tap(); app.buttons["dateRange-Today"].tap(); shot("final-date-range"); app.buttons["applyDateRange"].tap(); app.buttons["applyRecordsFilter"].tap()
        XCTAssertTrue(app.staticTexts["No records found"].waitForExistence(timeout: 5)); XCTAssertFalse(note.exists)
        app.buttons["Clear"].tap()
        XCTAssertTrue(note.waitForExistence(timeout: 5))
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
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForNonExistence(timeout:5))
        let tagNewNote = app.buttons["tagNewNote"]
        XCTAssertTrue(tagNewNote.waitForExistence(timeout:5))
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"hittable == true"),object:tagNewNote)],timeout:5),.completed)
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout:5))
        revealHomeFooter(app.buttons["editHomeTags"])
        app.buttons["editHomeTags"].tap()
        shot("home-tag-picker")
        app.buttons["home-select-Poster"].tap()
        app.buttons["saveHomeTags"].tap()
        XCTAssertFalse(app.buttons["home-tag-Poster"].exists)
        app.terminate();app.launch()
        XCTAssertTrue(app.buttons["editHomeTags"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["home-tag-Poster"].exists)
        revealHomeFooter(app.buttons["allHomeTags"])
        app.buttons["allHomeTags"].tap()
        XCTAssertTrue(app.buttons["Poster, 4 records"].exists)
        shot("home-all-tags")
    }
    private func revealHomeFooter(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let navigation = app.buttons["tab-record"]
        for _ in 0..<5 {
            if button.isHittable && button.frame.maxY < navigation.frame.minY - 8 { break }
            app.scrollViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(button.isHittable, "Page controls should scroll clear of the floating navigation", file: file, line: line)
        XCTAssertLessThan(button.frame.maxY, navigation.frame.minY, file: file, line: line)
    }
    func testFavoritePersists() {
        app.buttons["tab-find"].tap();app.buttons["findList"].tap();app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        app.buttons["favoriteRecord"].tap();XCTAssertEqual(app.buttons["favoriteRecord"].label,"Remove favorite")
        app.terminate();app.launch();app.buttons["tab-find"].tap();app.buttons["findList"].tap();app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.tap()
        XCTAssertEqual(app.buttons["favoriteRecord"].label,"Remove favorite")
        app.buttons["Back"].firstMatch.tap()
        app.buttons["findFilter"].tap()
        let viewed = app.switches["filterRecentlyViewed"], starred = app.switches["filterStarred"]
        viewed.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(viewed.value as? String, "1")
        starred.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(starred.value as? String, "1"); shot("final-filter-starred-viewed")
        app.buttons["applyRecordsFilter"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Graduation show poster")).firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Large type & whitespace")).firstMatch.exists)
        app.buttons["findFilter"].tap(); app.buttons["Clear"].tap(); app.buttons["applyRecordsFilter"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Large type & whitespace")).firstMatch.exists)
    }
    func testProfileAndPrivacyScreens() {
        app.buttons["tab-profile"].tap();XCTAssertTrue(app.staticTexts["Liu Luyao"].exists);shot("wireframe-profile")
        app.buttons["editProfileLink"].firstMatch.tap()
        XCTAssertTrue(app.buttons["saveProfile"].waitForExistence(timeout:4));shot("wireframe-edit-profile")
        app.buttons["Back"].firstMatch.tap();let privacy=app.buttons["Data and privacy"].firstMatch;revealHomeFooter(privacy);privacy.tap()
        XCTAssertTrue(app.buttons["exportBackup"].waitForExistence(timeout:4));shot("wireframe-privacy")
    }
    func testStructuredEditorPersists() {
        app.buttons["newNote"].tap();let title=app.textFields["noteTitle"];title.tap();title.typeText("Project sketch")
        app.buttons["addChecklist"].tap()
        let item=app.textFields["checklist-0"];if !item.isHittable {app.scrollViews["captureScroll"].swipeUp()};item.tap();item.typeText("Buy paint")
        app.buttons["dismissKeyboard"].tap();saveAndDismissConfirmation()
        app.terminate();app.launch();app.buttons["tab-find"].tap();app.buttons["findList"].tap();app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'note-' AND label CONTAINS %@", "Project sketch")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Buy paint"].waitForExistence(timeout:4))
    }

    func testHighFidelityScreensKeepPrimaryActionsReachable() {
        XCTAssertTrue(app.buttons["newNote"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["homeDrafts"].isHittable)
        XCTAssertTrue(app.buttons["homeSettings"].isHittable)
        shot("hifi-home")
        app.buttons["homeOverview"].tap()
        XCTAssertTrue(app.buttons["closeHomeOverview"].waitForExistence(timeout: 5))
        shot("hifi-overview")
        app.buttons["closeHomeOverview"].tap()

        app.buttons["newNote"].tap()
        let editor = app.textViews["thoughtText"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.textFields["noteTitle"].tap(); app.textFields["noteTitle"].typeText("A poster in two colors")
        editor.tap(); editor.typeText("A bus stop poster used just two colors.")
        shot("hifi-editor-keyboard")
        app.buttons["moreMaterials"].tap()
        XCTAssertTrue(app.buttons["material-table"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["material-image"].isHittable)
        shot("hifi-add-materials")
        app.buttons["Close add panel"].tap()
        app.buttons["exitEditor"].tap(); app.alerts.buttons["Discard record"].firstMatch.tap()
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"hittable == true"),object:app.buttons["tab-find"])],timeout:5),.completed)

        app.buttons["tab-find"].tap()
        XCTAssertTrue(app.buttons["tag-group-Poster"].waitForExistence(timeout: 5))
        shot("hifi-find-groups")
        app.buttons["tab-boards"].tap()
        XCTAssertTrue(app.staticTexts["Visual style exploration"].waitForExistence(timeout: 5))
        shot("hifi-boards")
        app.buttons["tab-profile"].tap()
        XCTAssertTrue(app.staticTexts["Liu Luyao"].waitForExistence(timeout: 5))
        shot("hifi-profile")
        let tags = app.buttons["Tag management"].firstMatch
        revealHomeFooter(tags)
        tags.tap()
        XCTAssertTrue(app.textFields["Search tags"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["View records tagged Poster"].exists)
        shot("hifi-tag-management")
        app.buttons["Back"].firstMatch.tap()
        let overview = app.buttons["Record overview"].firstMatch
        revealHomeFooter(overview);overview.tap()
        XCTAssertTrue(app.buttons["Show boards overview"].waitForExistence(timeout:5))
        shot("hifi-record-trends")
        app.buttons["Show boards overview"].tap()
        XCTAssertTrue(app.staticTexts["Items across boards"].waitForExistence(timeout:5))
        for _ in 0..<3 {if app.buttons["View my boards"].isHittable {break};app.scrollViews.firstMatch.swipeUp()}
        shot("hifi-board-trends")
        app.buttons["View my boards"].tap()
        XCTAssertTrue(app.staticTexts["My inspiration boards"].waitForExistence(timeout:5))
    }

    func testBoardQuickNoteAndSparkStayOnBoardAndPersist() {
        app.buttons["tab-boards"].tap(); app.staticTexts["Visual style exploration"].tap()
        let quick = app.buttons["boardQuickNote"], boardScroll = app.scrollViews["boardScroll"]
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        for _ in 0..<5 { if quick.isHittable { break }; boardScroll.swipeUp() }
        quick.tap(); app.buttons["Text"].tap()
        let text = app.textViews["boardQuickText"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save to board"].isEnabled)
        text.tap(); text.typeText("Try a warmer paper texture")
        app.buttons["Save to board"].tap()
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        XCTAssertFalse(text.exists)
        let newCard = app.buttons["Try a warmer paper texture"]
        for _ in 0..<5 { if newCard.isHittable { break }; boardScroll.swipeUp() }
        XCTAssertTrue(newCard.exists)
        shot("hifi-board-quick-note-added")

        let spark = app.buttons["AI Idea Spark"]
        for _ in 0..<5 { if spark.isHittable { break }; boardScroll.swipeDown() }
        spark.tap()
        XCTAssertTrue(app.staticTexts["Contrast in everyday objects"].waitForExistence(timeout: 5))
        let skip = app.buttons["sparkSkip"]
        if !skip.isHittable { app.scrollViews.firstMatch.swipeUp() }
        skip.tap()
        XCTAssertTrue(app.staticTexts["Change the viewpoint"].exists)
        shot("hifi-spark-next-idea")
        app.buttons["sparkAdd"].tap()
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["sparkAdd"].exists)

        app.terminate(); app.launch()
        app.buttons["tab-boards"].tap(); app.staticTexts["Visual style exploration"].tap()
        for _ in 0..<5 { if newCard.isHittable { break }; boardScroll.swipeUp() }
        XCTAssertTrue(newCard.exists)
        XCTAssertTrue(app.buttons["Change the viewpoint"].exists)
        newCard.tap()
        XCTAssertTrue(app.buttons["editRecord"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Try a warmer paper texture"].firstMatch.exists)
    }

    func testNewBoardStagesMaterialsUntilSaveAndCancelsWithoutRecords() {
        func reveal(_ element: XCUIElement, in scroll: XCUIElement, swipingUp: Bool = true) {
            func visibleScrollFrame() -> CGRect {
                let appFrame = app.frame
                var visible = scroll.frame.intersection(appFrame)
                guard !visible.isNull, !visible.isEmpty else { return .zero }
                for keyboard in app.keyboards.allElementsBoundByIndex where keyboard.exists {
                    let keyboardFrame = keyboard.frame.intersection(appFrame)
                    if !keyboardFrame.isNull, !keyboardFrame.isEmpty, visible.intersects(keyboardFrame) {
                        visible.size.height = max(0, keyboardFrame.minY - visible.minY)
                    }
                }
                return visible
            }
            for _ in 0..<5 {
                let visible = visibleScrollFrame()
                if element.exists, element.isHittable, visible.contains(element.frame) { break }
                guard visible.width > 16, visible.height > 44 else {
                    XCTFail("The requested scroll view must have a usable area above the keyboard")
                    return
                }
                let appFrame = app.frame
                let origin = app.coordinate(withNormalizedOffset: .zero)
                let upper = origin.withOffset(CGVector(dx: visible.midX - appFrame.minX,
                                                      dy: visible.minY + visible.height * 0.2 - appFrame.minY))
                let lower = origin.withOffset(CGVector(dx: visible.midX - appFrame.minX,
                                                      dy: visible.minY + visible.height * 0.8 - appFrame.minY))
                // Stay within the requested scroll view and above the keyboard throughout the drag.
                if swipingUp { lower.press(forDuration: 0.05, thenDragTo: upper) }
                else { upper.press(forDuration: 0.05, thenDragTo: lower) }
            }
            XCTAssertTrue(element.isHittable)
            XCTAssertTrue(visibleScrollFrame().contains(element.frame), "The entire target must be visible above the keyboard")
        }
        func tapStableCenter(_ element: XCUIElement, in scroll: XCUIElement? = nil) {
            var previousFrame: CGRect?
            var stableSince: TimeInterval?
            let deadline = ProcessInfo.processInfo.systemUptime + 5
            var settled = false
            var lastFrame = CGRect.null, lastAppFrame = CGRect.null
            var lastKeyboardFrames: [CGRect] = []
            var lastExists = false, lastHittable = false
            while ProcessInfo.processInfo.systemUptime < deadline {
                lastExists = element.exists
                lastHittable = lastExists && element.isHittable
                lastFrame = lastExists ? element.frame : .null
                lastAppFrame = app.frame
                lastKeyboardFrames = app.keyboards.allElementsBoundByIndex.compactMap { keyboard in
                    guard keyboard.exists else { return nil }
                    let visibleFrame = keyboard.frame.intersection(lastAppFrame)
                    return visibleFrame.isNull || visibleFrame.isEmpty ? nil : visibleFrame
                }
                let covered = lastKeyboardFrames.contains { $0.intersects(lastFrame) }
                let now = ProcessInfo.processInfo.systemUptime
                if lastExists && lastHittable && !lastFrame.isNull && !lastFrame.isEmpty
                    && lastAppFrame.contains(lastFrame) && !covered {
                    if previousFrame != lastFrame {
                        previousFrame = lastFrame; stableSince = now
                    } else if let stableSince, now - stableSince >= 0.6 {
                        settled = true
                        break
                    }
                } else {
                    previousFrame = nil; stableSince = nil
                    // The keyboard may finish entering after the first reveal() snapshot.
                    // Scroll again using its now-current visible boundary before settling.
                    if let scroll, lastExists { reveal(element, in: scroll) }
                }
                let remaining = deadline - ProcessInfo.processInfo.systemUptime
                if remaining > 0 { Thread.sleep(forTimeInterval: min(0.15, remaining)) }
            }
            XCTAssertTrue(settled, "The button must settle outside the keyboard before tapping. exists=\(lastExists), hittable=\(lastHittable), frame=\(lastFrame), app=\(lastAppFrame), keyboards=\(lastKeyboardFrames)")
            guard settled else { return }
            let frame = element.frame, appFrame = app.frame
            // iPad/Duo can retain a stale hittablePoint after keyboard-driven sheet movement.
            // Derive the tap from the current, stable element frame rather than that cached point.
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX - appFrame.minX, dy: frame.midY - appFrame.minY)).tap()
        }
        func beginBoard(_ name: String, link: String) {
            app.buttons["tab-boards"].tap()
            let create = app.buttons["createBoard"]
            XCTAssertTrue(create.waitForExistence(timeout: 5)); reveal(create, in: app.scrollViews.firstMatch); create.tap()
            let title = app.descendants(matching: .any).matching(identifier: "boardTitle").firstMatch
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            let formScroll = app.scrollViews["boardFormScroll"]
            XCTAssertTrue(formScroll.waitForExistence(timeout: 5))
            shot("revision-new-board-empty")
            title.tap(); title.typeText(name)
            let linkButton = app.buttons["Add link"]
            reveal(linkButton, in: formScroll); tapStableCenter(linkButton, in: formScroll)
            let alert = app.alerts["Add link"]
            XCTAssertTrue(alert.waitForExistence(timeout: 5))
            alert.textFields.firstMatch.tap(); alert.textFields.firstMatch.typeText(link)
            XCTAssertEqual(alert.textFields.firstMatch.value as? String, link)
            let addLink = alert.buttons["Add"]
            XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"hittable == true"),object:addLink)],timeout:5) == .completed)
            tapStableCenter(addLink)
            XCTAssertTrue(alert.waitForNonExistence(timeout:5), "Adding the link must dismiss its input dialog")
            let staged = app.staticTexts["pendingBoardItems"]
            // Adding a link can leave a short viewport scrolled down to its action.
            // Return to the summary above the illustration before checking it.
            reveal(staged, in: formScroll, swipingUp: false)
            shot("board-after-staged-link")
            XCTAssertTrue(staged.waitForExistence(timeout: 5))
            XCTAssertEqual(staged.label, "1 item selected")
        }
        func find(_ query: String, expectedCount: Int) {
            app.buttons["tab-find"].tap()
            let search = app.textFields["findSearch"]
            XCTAssertTrue(search.waitForExistence(timeout: 5)); search.tap(); search.typeText(query)
            let matching = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'note-'"))
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in matching.count == expectedCount }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed)
        }

        beginBoard("Staged cancel board", link: "https://example.com/mosaic-staged-cancel")
        app.navigationBars.buttons["Cancel"].firstMatch.tap()
        app.alerts["Discard board changes?"].buttons["Discard"].tap()
        app.terminate(); app.launch()
        app.buttons["tab-boards"].tap()
        XCTAssertFalse(app.staticTexts["Staged cancel board"].exists)
        find("mosaic-staged-cancel", expectedCount: 0)

        beginBoard("Saved material board", link: "https://example.com/mosaic-staged-save")
        app.buttons["saveBoard"].tap()
        XCTAssertTrue(app.staticTexts["Saved material board"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        app.buttons["tab-boards"].tap()
        app.staticTexts["Saved material board"].tap()
        XCTAssertTrue(app.buttons["example.com"].waitForExistence(timeout: 5))
        app.buttons["Back"].firstMatch.tap()
        find("mosaic-staged-save", expectedCount: 1)
    }
}
