import XCTest

final class WorkspaceFlowTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    func testTrashRestoreAndStatistics() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)"]
        app.launch(); app.buttons["newNote"].firstMatch.tap(); let editor = app.textViews["thoughtText"]
        editor.tap(); editor.typeText("Recover this idea"); app.buttons["finishTyping"].tap(); app.buttons["saveNote"].tap(); app.buttons["finishCapture"].tap()
        app.staticTexts["Recover this idea"].tap(); app.buttons["删除记录"].tap(); app.alerts.buttons["删除记录"].tap()
        app.buttons["我的"].firstMatch.tap(); app.buttons["最近删除"].tap()
        XCTAssertTrue(app.staticTexts["Recover this idea"].waitForExistence(timeout: 5)); app.buttons["恢复"].tap(); XCTAssertTrue(app.staticTexts["最近删除为空"].waitForExistence(timeout: 5))
        app.buttons["BackButton"].tap(); app.buttons["记录与灵感板概览"].tap()
        XCTAssertTrue(app.staticTexts["每月记录趋势"].waitForExistence(timeout: 5))
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "real-statistics"; shot.lifetime = .keepAlways; add(shot)
        app.terminate(); app.launch(); app.buttons["查找"].firstMatch.tap(); app.buttons["findList"].tap(); XCTAssertTrue(app.staticTexts["Recover this idea"].waitForExistence(timeout: 5))
    }
    func testBoardAndProfilePersist() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)"]
        app.launch(); app.buttons["灵感板"].firstMatch.tap(); app.buttons["createBoard"].tap()
        let name = app.textFields["boardTitle"]; name.tap(); name.typeText("Visual study"); app.buttons["saveBoard"].tap()
        app.staticTexts["Visual study"].tap(); app.buttons["添加文字卡片"].tap()
        let idea = app.textFields["写下一个想法"]; idea.tap(); idea.typeText("Warm colors"); app.buttons["保存到灵感板"].tap()
        XCTAssertTrue(app.buttons["demoLinks"].waitForExistence(timeout: 5)); app.buttons["demoLinks"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "没有连接 AI 服务")).firstMatch.exists)
        app.buttons["完成"].tap(); let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "board-canvas"; shot.lifetime = .keepAlways; add(shot)
        app.terminate(); app.launch(); app.buttons["灵感板"].firstMatch.tap(); XCTAssertTrue(app.staticTexts["Visual study"].waitForExistence(timeout: 5))
        app.buttons["我的"].firstMatch.tap(); app.buttons["个人信息"].firstMatch.tap()
        let profile = app.textFields["profileName"]; profile.tap(); profile.press(forDuration: 1); if app.menuItems["Select All"].exists { app.menuItems["Select All"].tap(); profile.typeText("Mosaic Tester") } else { profile.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "Mosaic Tester") }
        app.buttons["saveProfile"].tap(); app.terminate(); app.launch(); app.buttons["我的"].firstMatch.tap(); XCTAssertTrue(app.staticTexts["Mosaic Tester"].waitForExistence(timeout: 5))
    }
    func testStructuredEditorSurvivesSaveAndRelaunch() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)"]
        app.launch(); app.buttons["newNote"].firstMatch.tap()
        let title = app.textFields["noteTitle"]; title.tap(); title.typeText("Project sketch"); app.buttons["dismissKeyboard"].tap()
        app.buttons["addChecklist"].tap()
        let item = app.textFields["checklist-0"]; item.tap(); item.typeText("Buy paint"); app.buttons["dismissKeyboard"].tap()
        app.buttons["完成待办"].tap(); app.buttons["addTable"].tap()
        let cell = app.textFields["cell-0-0"]; if !cell.isHittable { app.scrollViews["captureScroll"].swipeUp() }
        cell.tap(); cell.typeText("Friday"); app.buttons["dismissKeyboard"].tap()
        app.buttons["saveNote"].tap(); app.buttons["finishCapture"].tap()
        app.terminate(); app.launch(); app.buttons["查找"].firstMatch.tap(); app.buttons["findList"].tap(); app.staticTexts["Project sketch"].tap()
        XCTAssertTrue(app.staticTexts["Friday"].waitForExistence(timeout: 5))
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "structured-detail"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["editRecord"].tap(); XCTAssertEqual(app.textFields["noteTitle"].value as? String, "Project sketch")
        XCTAssertEqual(app.textFields["checklist-0"].value as? String, "Buy paint")
        XCTAssertTrue(app.buttons["标记未完成"].exists)
    }
    func testFindFavoriteAndDetailPersist() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)"]
        app.launch()
        app.buttons["newNote"].firstMatch.tap()
        let editor = app.textViews["thoughtText"]
        editor.tap(); editor.typeText("Poster inspiration")
        app.buttons["finishTyping"].tap(); app.buttons["saveNote"].tap(); app.buttons["finishCapture"].tap()
        let search = app.textFields["findSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText("Poster")
        app.buttons["findList"].tap()
        app.staticTexts["Poster inspiration"].tap()
        let favorite = app.buttons["favoriteRecord"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 5))
        favorite.tap()
        XCTAssertEqual(favorite.label, "取消收藏")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "favorite-detail"; shot.lifetime = .keepAlways; add(shot)
        app.terminate(); app.launch()
        app.buttons["查找"].firstMatch.tap()
        app.buttons["findList"].tap()
        app.staticTexts["Poster inspiration"].tap()
        XCTAssertTrue(favorite.waitForExistence(timeout: 5))
        XCTAssertEqual(favorite.label, "取消收藏")
        app.buttons["editRecord"].tap()
        XCTAssertEqual(editor.value as? String, "Poster inspiration")
    }
    func testCategoryHomeAndRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--test-session=\(UUID().uuidString)", "-AppleLanguages", "(en)"]
        app.launch()
        let category = app.buttons["category-travel"]
        XCTAssertTrue(category.waitForExistence(timeout: 10))
        let home = XCTAttachment(screenshot: app.screenshot()); home.name = "record-home"; home.lifetime = .keepAlways; add(home)
        category.tap()
        app.buttons["categoryNewNote"].tap()
        let editor = app.textViews["thoughtText"]
        XCTAssertTrue(editor.waitForExistence(timeout: 4))
        editor.tap(); editor.typeText("Travel category survives relaunch")
        app.buttons["finishTyping"].tap()
        app.buttons["saveNote"].tap()
        app.buttons["finishCapture"].tap()
        let recordTab = app.buttons["记录"].firstMatch
        XCTAssertTrue(recordTab.waitForExistence(timeout: 5))
        recordTab.tap()
        // Reopen the category from its retained navigation stack after recording.
        let back = app.buttons["BackButton"]
        if back.exists { back.tap() }
        else if app.navigationBars.buttons.firstMatch.exists { app.navigationBars.buttons.firstMatch.tap() }
        XCTAssertTrue(app.buttons["category-travel"].waitForExistence(timeout: 4))
        app.terminate(); app.launch()
        app.buttons["category-travel"].tap()
        XCTAssertTrue(app.staticTexts["Travel category survives relaunch"].waitForExistence(timeout: 4))
        let saved = XCTAttachment(screenshot: app.screenshot()); saved.name = "category-saved"; saved.lifetime = .keepAlways; add(saved)
    }
}
