import SwiftUI
import XCTest

/// 홈 화면 겨울 장식 — 12월 1일에 켜지고 3월 1일에 저절로 꺼진다.
final class WinterDecorationTests: XCTestCase {
    private let seoul = TimeZone(identifier: "Asia/Seoul")!

    private func isActive(_ iso: String) -> Bool {
        WinterSeason.isActive(on: ISO8601DateFormatter().date(from: iso)!, timeZone: seoul)
    }

    func test_season_startsDecemberFirst_endsMarchFirst() {
        XCTAssertFalse(isActive("2026-11-30T23:59:59+09:00"))
        XCTAssertTrue(isActive("2026-12-01T00:00:00+09:00"))
        XCTAssertTrue(isActive("2026-12-31T23:59:59+09:00"))
        XCTAssertTrue(isActive("2027-01-01T00:00:00+09:00"))
        XCTAssertTrue(isActive("2028-02-29T23:59:59+09:00"))
        XCTAssertFalse(isActive("2027-03-01T00:00:00+09:00"))
        XCTAssertFalse(isActive("2027-07-15T12:00:00+09:00"))
    }

    func test_snowflakes_fallAndStayInsideScreenWidth() {
        let size = CGSize(width: 402, height: 874)
        for index in 0..<70 {
            let flake = SnowfallView.flake(index, at: 1_000, in: size).rect
            XCTAssertTrue((-20...422).contains(flake.minX), "\(index): \(flake)")
            XCTAssertTrue((-10...874).contains(flake.minY), "\(index): \(flake)")
        }
        let before = SnowfallView.flake(3, at: 1_000, in: size).rect.minY
        let after = SnowfallView.flake(3, at: 1_000.1, in: size).rect.minY
        XCTAssertGreaterThan(after, before)
    }

    func test_snowCap_staysInsideItsFrame() {
        for width in [100.0, 327.0, 392.0] {
            let frame = CGRect(x: 0, y: 0, width: width, height: 20)
            let bounds = SnowCapShape(seed: 2, cornerRadius: 12).path(in: frame).boundingRect
            XCTAssertTrue(frame.insetBy(dx: -1, dy: -1).contains(bounds), "\(width): \(bounds)")
        }
    }
}
