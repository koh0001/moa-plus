import XCTest

/// 겨울 첫 화면 — 눈이 내리고 쌓여 있어도 버튼이 그대로 눌리는지.
final class WinterHomeUITests: XCTestCase {
    @MainActor
    func testWinterHome_buttonsStayTappable() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-winterHome"]
        app.launch()

        XCTAssertTrue(app.buttons["모아키 설정"].waitForExistence(timeout: 10))
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "winter-home"
        shot.lifetime = .keepAlways
        add(shot)

        XCTAssertTrue(app.buttons["iOS 설정 열기"].isHittable)
        for label in ["제스처 연습하기", "자판 연습", "모아키 설정"] {
            // 눈이 덮은 윗변 바로 아래를 누른다 — 눈이 터치를 가로채면 화면이 안 넘어간다.
            app.buttons[label].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
            let back = app.navigationBars.buttons.element(boundBy: 0)
            XCTAssertTrue(back.waitForExistence(timeout: 5), "‘\(label)’ 이 눌리지 않았다")
            back.tap()
            XCTAssertTrue(app.buttons[label].waitForExistence(timeout: 5))
        }
    }
}
