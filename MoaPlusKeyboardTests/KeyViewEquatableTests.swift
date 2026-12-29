import Combine
import XCTest
@testable import MoaPlusKeyboard

/// 키 하나를 칠 때 나머지 키를 건너뛰는 비교. 너무 헐거우면 화면이 옛 모습으로 남는다.
@MainActor
final class KeyViewEquatableTests: XCTestCase {
    private func key(pressed: Bool = false, shift: ShiftState = .off) -> KeyView {
        KeyView(content: .consonant(.ㄱ), keySize: CGSize(width: 50, height: 50), isPressed: pressed,
                previewVowel: nil, longPressNumber: nil, shiftState: shift, onLongPress: { _ in true },
                onBackspacePressStart: nil, onBackspacePressEnd: nil,
                onGestureStart: { _ in }, onGestureMove: { _ in }, onGestureEnd: {})
    }

    func test_sameKey_isSkipped() {
        XCTAssertEqual(key(), key())
    }

    func test_visibleChange_isRedrawn() {
        XCTAssertNotEqual(key(), key(pressed: true))
        XCTAssertNotEqual(key(), key(shift: .on))
    }

    /// 키 뷰는 색·글자 크기·글래스를 `KeyboardSettings.shared` 에서 바로 읽는다 — 설정이 바뀌면 달라야 한다.
    func test_settingsChange_isRedrawn() {
        let before = key()
        KeyboardSettings.shared.objectWillChange.send()
        XCTAssertNotEqual(before, key())
    }
}
