import XCTest
@testable import MoaPlusKeyboard

/// 오타 후보 자동 표시 — 긋기 직후 첫 입력이 백스페이스면 그 긋기 로그 줄에
/// `GestureDebugLog.deletedMark` 가 붙는다 (메일 제보 "오타가 나면 그대로 저장해 달라").
final class KeyboardViewModelTypoMarkTests: XCTestCase {

    private var vm: KeyboardViewModel!
    private var originalLogEnabled = true

    /// 한글 레이아웃 row 1 col 4 = ㄱ.
    private let giyeok = (row: 1, column: 4)

    override func setUp() {
        super.setUp()
        originalLogEnabled = KeyboardSettings.shared.gestureDebugLogEnabled
        KeyboardSettings.shared.gestureDebugLogEnabled = true
        GestureDebugLog.clear()
        vm = KeyboardViewModel()
    }

    override func tearDown() {
        vm = nil
        GestureDebugLog.clear()
        KeyboardSettings.shared.gestureDebugLogEnabled = originalLogEnabled
        super.tearDown()
    }

    private func swipeRight(on key: (row: Int, column: Int)) {
        let origin = CGPoint(x: 100, y: 100)
        vm.gestureStarted(row: key.row, column: key.column, at: origin)
        for i in 1...6 {
            vm.gestureMoved(to: CGPoint(x: origin.x + CGFloat(i) * 10, y: origin.y))
        }
        vm.gestureEnded(row: key.row, column: key.column)
    }

    private var lines: [String] { GestureDebugLog.recentLines() }

    func test_gestureThenBackspace_marksLine() {
        swipeRight(on: giyeok)
        XCTAssertEqual(lines.count, 1)
        vm.deleteBackward()
        XCTAssertTrue(lines.last?.hasSuffix(GestureDebugLog.deletedMark) == true, lines.last ?? "")
    }

    /// 반복 삭제(꾹 누르기)도 표시는 한 번만.
    func test_repeatedBackspace_marksOnce() {
        swipeRight(on: giyeok)
        vm.deleteBackward()
        vm.deleteBackward()
        vm.deleteBackward()
        let mark = GestureDebugLog.deletedMark
        XCTAssertEqual(lines.last?.components(separatedBy: mark).count, 2, "표시가 한 번만 붙어야 한다")
    }

    /// 긋기 뒤 스페이스를 쳤다면 그 뒤 백스페이스는 스페이스를 지우는 것 — 표시 안 함.
    func test_otherInputBetween_clearsPending() {
        swipeRight(on: giyeok)
        vm.inputSpace()
        vm.deleteBackward()
        XCTAssertFalse(lines.last?.hasSuffix(GestureDebugLog.deletedMark) == true)
    }

    /// 다음 키를 누르기 시작하면(탭 포함) 대기가 풀린다.
    func test_nextKeyPress_clearsPending() {
        swipeRight(on: giyeok)
        vm.gestureStarted(row: giyeok.row, column: giyeok.column, at: CGPoint(x: 100, y: 100))
        vm.gestureEnded(row: giyeok.row, column: giyeok.column)   // 탭 = ㄱ
        vm.deleteBackward()
        XCTAssertFalse(lines.last?.hasSuffix(GestureDebugLog.deletedMark) == true)
    }

    /// 로그가 꺼져 있으면 아무것도 쓰지 않는다.
    func test_logDisabled_noMark() {
        KeyboardSettings.shared.gestureDebugLogEnabled = false
        swipeRight(on: giyeok)
        vm.deleteBackward()
        XCTAssertTrue(lines.isEmpty)
    }
}

/// 겹받침 오타 자동 교정 (설정, 기본 꺼짐).
final class DoubleFinalTypoTests: XCTestCase {
    private final class Host: KeyboardViewModelDelegate {
        var text = ""
        var hasContext = true
        var selecting = false
        func hostHasSelection() -> Bool { selecting }
        func insertText(_ string: String) { text.append(string) }
        func deleteBackward() { if !text.isEmpty { text.removeLast() } }
        func updateComposingText(from previous: String, to current: String) {
            for _ in previous { deleteBackward() }
            text.append(current)
        }
        func switchToNextKeyboard() {}
        func triggerHapticFeedback() {}
        func moveCursor(by offset: Int) {}
        func textBeforeCursor() -> String? { hasContext ? text : nil }
    }

    private var vm: KeyboardViewModel!
    private var host: Host!
    private var savedEnabled = false

    override func setUp() {
        super.setUp()
        savedEnabled = KeyboardSettings.shared.doubleFinalTypoFixEnabled
        KeyboardSettings.shared.doubleFinalTypoFixEnabled = true
        host = Host()
        vm = KeyboardViewModel()
        vm.delegate = host
    }

    override func tearDown() {
        KeyboardSettings.shared.doubleFinalTypoFixEnabled = savedEnabled
        vm = nil
        host = nil
        super.tearDown()
    }

    /// 완성 글자를 자소로 풀어 친다.
    private func type(_ word: String) {
        for character in word {
            guard let (cho, jung, jong) = HangulConstants.decomposeSyllable(character) else { return XCTFail("\(character)") }
            vm.inputConsonant(cho)
            vm.inputVowel(jung)
            if let final = Choseong.allCases.first(where: { Jongseong.from($0) == jong }) { vm.inputConsonant(final) }
        }
    }

    private func typed(_ word: String, then finish: () -> Void) -> String {
        host.text = ""
        vm.resetComposer()
        type(word)
        finish()
        return host.text
    }

    func test_allPairs_fixedOnSpace() {
        for (wrong, right) in HangulConstants.doubleFinalTypos {
            XCTAssertEqual(typed(wrong) { vm.inputSpace() }, right + " ", wrong)
        }
    }

    func test_addedPairs() {
        let added = ["끄낳": "끊", "자낳": "잖", "고럼": "곪", "구럼": "굶", "아럼": "앎",
                     "오럼": "옮", "떠럽": "떫", "야럽": "얇", "후릍": "훑"]
        XCTAssertEqual(HangulConstants.doubleFinalTypos.count, 33)
        for (wrong, right) in added {
            XCTAssertEqual(typed(wrong) { vm.inputSpace() }, right + " ", wrong)
        }
    }

    func test_otherEndings() {
        XCTAssertEqual(typed("모갓") { vm.inputReturn() }, "몫\n")
        XCTAssertEqual(typed("모갓") { vm.inputSymbol(".") }, "몫.")
        XCTAssertEqual(typed("모갓") { vm.inputNumber("1") }, "몫1")
        XCTAssertEqual(typed("모갓") { vm.toggleSymbolMode() }, "몫")
    }

    func test_nextSyllable() {
        XCTAssertEqual(typed("바록은") {}, "밝은")
        // 다음 자음이 오타 받침과 먼저 겹받침이 됐다가 모음에서 갈라지는 경로 (ㄱ+ㅅ, ㅂ+ㅅ).
        XCTAssertEqual(typed("바록스") {}, "밝스")
        XCTAssertEqual(typed("너럽스") {}, "넓스")
    }

    func test_realWordsUntouched() {
        for word in ["바로가", "기록", "파랗", "고릿적", "모가"] {
            XCTAssertEqual(typed(word) { vm.inputSpace() }, word + " ", word)
        }
    }

    func test_disabled_unchanged() {
        KeyboardSettings.shared.doubleFinalTypoFixEnabled = false
        XCTAssertEqual(typed("모갓") { vm.inputSpace() }, "모갓 ")
    }

    func test_noHostContext_unchanged() {
        host.hasContext = false
        XCTAssertEqual(typed("모갓") { vm.inputSpace() }, "모갓 ")
    }

    func test_selection_unchanged() {
        host.selecting = true
        XCTAssertEqual(typed("모갓") { vm.inputSpace() }, "모갓 ")
    }

    func test_cursorMove_doesNotRewrite() {
        XCTAssertEqual(typed("모갓") { vm.moveCursor(by: -1) }, "모갓")
    }
}
