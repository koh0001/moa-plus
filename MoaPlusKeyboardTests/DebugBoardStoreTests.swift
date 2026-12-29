import XCTest

/// 입력 기록 보드 저장소 — 옛 기록이 살아남는지, 보낸 것만 "보냄" 이 되는지.
final class DebugBoardStoreTests: XCTestCase {
    private let suite = "DebugBoardStoreTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// `sentAt` 이 없던 v2.3.3 이하의 저장 형식.
    func test_oldFormatEntriesSurvive() {
        let json = #"[{"id":"6F1D50BD-BFDC-41F9-B958-50A5983A6942","date":700000000,"text":"옛 기록"}]"#
        defaults.set(Data(json.utf8), forKey: "debugBoardEntries")

        let store = DebugBoardStore(defaults: defaults)

        XCTAssertEqual(store.olderEntries.map(\.text), ["옛 기록"])
        XCTAssertNil(store.entries.first?.sentAt)
    }

    func test_newAndOlderEntriesAreSeparated() {
        XCTAssertTrue(DebugBoardStore(defaults: defaults).save("예전"))
        let reopened = DebugBoardStore(defaults: defaults)
        XCTAssertTrue(reopened.save("방금"))
        XCTAssertFalse(reopened.save("  \n"))

        XCTAssertEqual(reopened.newEntries.map(\.text), ["방금"])
        XCTAssertEqual(reopened.olderEntries.map(\.text), ["예전"])

        reopened.delete(ids: Set(reopened.olderEntries.map(\.id)))
        XCTAssertEqual(reopened.entries.map(\.text), ["방금"])
    }

    func test_onlyEntriesInTheReportAreMarkedSent() {
        let store = DebugBoardStore(defaults: defaults)
        XCTAssertTrue(store.save("보낸 것"))
        let report = store.makeReport()
        XCTAssertTrue(store.save("그 뒤에 저장한 것"))
        store.markSent(report.entryIDs)

        let reopened = DebugBoardStore(defaults: defaults)
        XCTAssertEqual(reopened.entries.filter { $0.sentAt != nil }.map(\.text), ["보낸 것"])
    }

    func test_reportFileWithoutEntriesStillHasSettings() throws {
        let report = DebugBoardStore(defaults: defaults).makeReport()
        let url = try report.writeTemporaryFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let text = try String(contentsOf: url, encoding: .utf8)

        XCTAssertEqual(url.pathExtension, "txt")
        XCTAssertTrue(report.entryIDs.isEmpty)
        XCTAssertTrue(text.contains("(저장된 기록 없음)"))
        XCTAssertTrue(text.contains("[설정 요약]"))
    }
}
