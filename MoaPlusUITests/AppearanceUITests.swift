import XCTest

/// 외형 설정 — 새 항목이 보이고, 리퀴드 글래스는 iOS 26 이상에서만 보인다.
final class AppearanceUITests: XCTestCase {
    @MainActor
    func testKeyTextAndGlassRows() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        app.launch()
        app.buttons["모아키 설정"].tap()
        let row = app.staticTexts["외형"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        reveal(app.sliders["글자 크기"], in: app)
        shot(app, "appearance-text")
        reveal(app.sliders["키보드 배경 진하기"], in: app)
        app.swipeUp(velocity: .slow)
        let glass = app.switches["리퀴드 글래스 키"].firstMatch
        if #available(iOS 26.0, *) {
            XCTAssertTrue(glass.waitForExistence(timeout: 3))
        } else {
            XCTAssertFalse(glass.waitForExistence(timeout: 3), "iOS 26 미만에서 리퀴드 글래스가 보인다")
        }
        shot(app, "appearance-shape")
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !(element.waitForExistence(timeout: 1) && element.isHittable) {
            app.swipeUp(velocity: .slow)
        }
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
