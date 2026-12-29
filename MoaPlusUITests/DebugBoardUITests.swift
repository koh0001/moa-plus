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

        // 공유를 끝내면(여기서는 복사) 보냈는지 묻고, 그렇다고 해야 "보냄" 이 붙는다.
        app.swipeUp()
        reveal(app.buttons["파일로 공유하기"], in: app)
        app.buttons["파일로 공유하기"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 30))
        let copy = app.cells.matching(NSPredicate(format: "label IN {'Copy', '복사'}")).firstMatch
        copy.tap()
        let confirm = app.alerts.buttons["보냄으로 표시"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "보냈는지 묻지 않았다")
        shot(app, "board-confirm")
        confirm.tap()
        // 알림이 닫히는 동안에는 뒤로 버튼이 잠겨 있어 탭이 무시된다.
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["입력 기록 보드"].waitForNonExistence(timeout: 5))
        openBoard(app)
        XCTAssertFalse(app.staticTexts["저장했습니다"].exists)
        XCTAssertFalse(app.staticTexts["방금 저장한 기록 1개"].exists)
        reveal(app.staticTexts[text], in: app)
        XCTAssertTrue(app.staticTexts["보냄"].firstMatch.exists)
        shot(app, "board-older")
    }

    @MainActor
    private func openBoard(_ app: XCUIApplication) {
        reveal(app.staticTexts["입력 기록 보드"], in: app)
        let row = app.staticTexts["입력 기록 보드"].firstMatch
        row.tap()
        // 스크롤이 막 멈춘 직후의 탭은 가끔 빗나간다.
        if !app.textViews["debugBoard.editor"].waitForExistence(timeout: 5) { row.tap() }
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
