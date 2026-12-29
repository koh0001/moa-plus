import XCTest

/// 입력 기록 보드 — 저장 표시, 방금/이전 구분, 기록 없이도 열리는 공유 시트.
final class DebugBoardUITests: XCTestCase {
    @MainActor
    func testSave_showsConfirmationThenMovesToOlder() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        app.launch()
        app.buttons["모아키 설정"].tap()
        openBoard(app)

        // 기록이 하나도 없는 상태에서도 보낼 수 있어야 한다.
        reveal(app.buttons["파일로 공유하기"], in: app)
        app.buttons["파일로 공유하기"].tap()
        let sheet = app.otherElements["ActivityListView"]
        // 시트 내용은 다른 프로세스가 그려 늦게 뜬다 — 닫기 버튼이 나올 때까지 기다린다.
        let close = app.buttons["header.closeButton"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 30), "공유 시트가 뜨지 않았다")
        shot(app, "report-share")
        close.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10))

        let text = "ui-\(Int(Date().timeIntervalSince1970))"
        let editor = app.textViews["debugBoard.editor"]
        while !editor.isHittable { app.swipeDown() }
        editor.tap()
        editor.typeText(text)
        app.buttons["기록 저장"].tap()
        XCTAssertTrue(app.staticTexts["저장했습니다"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["방금 저장한 기록 1개"].waitForExistence(timeout: 5))
        shot(app, "board-saved")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["입력 기록 보드"].waitForNonExistence(timeout: 5))
        openBoard(app)
        XCTAssertFalse(app.staticTexts["저장했습니다"].exists)
        XCTAssertFalse(app.staticTexts["방금 저장한 기록 1개"].exists)
        reveal(app.staticTexts[text], in: app)
        shot(app, "board-older")
    }

    @MainActor
    private func openBoard(_ app: XCUIApplication) {
        reveal(app.staticTexts["입력 기록 보드"], in: app)
        app.staticTexts["입력 기록 보드"].firstMatch.tap()
        XCTAssertTrue(app.textViews["debugBoard.editor"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !(element.waitForExistence(timeout: 1) && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.isHittable, "화면에서 찾지 못했다: \(element)")
    }

    @MainActor
    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
