---
paths:
  - "MoaPlusKeyboard/ViewModels/KeyboardViewModel.swift"
  - "MoaPlusKeyboard/Engine/HangulComposer.swift"
  - "MoaPlusKeyboard/Models/HangulJamo.swift"
  - "MoaPlusKeyboard/Utilities/HangulConstants.swift"
  - "MoaPlus/Settings/BackspaceSettingsView.swift"
  - "MoaPlusKeyboardTests/HangulComposer*"
  - "MoaPlusKeyboardTests/*Backspace*"
  - "MoaPlusKeyboardTests/*Cheonjiin*"
---

# 한글 조합 · 천지인 · 백스페이스

## HangulComposer State (6 cases)
```swift
enum State: Equatable {
    case empty
    case choseong(Choseong)
    case choseongJungseong(Choseong, Jungseong)
    case complete(Choseong, Jungseong, Jongseong)
    case standaloneVowel(Jungseong)              // 자음 없는 모음 (이모티콘 ㅜㅜ + 천지인 합성용)
    case dotPending(choseong: Choseong?, dotCount: Int)  // ㆍ 누적 (1-2 dots, 3-stroke 천지인)
}
```

## 천지인 합성 규칙
**단독 키 입력:**
- ㅣ tap = ㅣ
- ㅡ tap = ㅡ
- ㆍ tap = ㆍ (pending, 다음 입력 대기)

**모음 키 4방향 드래그 (single):**
| 키 | ← | → | ↑ | ↓ |
|----|----|----|----|----|
| ㅣ | ㅓ | ㅏ | ㅕ | ㅑ |
| ㅡ | ㅛ | ㅠ | ㅗ | ㅜ |

**멀티 스트로크 (3 directions):**
| ㅡ 패턴 | 결과 | ㅣ 패턴 | 결과 |
|---------|------|---------|------|
| ↑→ | ㅘ | ←→ | ㅔ |
| ↑→← | ㅙ | →← | ㅐ |
| ↑← | ㅚ | ↑→ | ㅖ |
| ↓← | ㅝ | ↓→ | ㅒ |
| ↓←→ | ㅞ | | |
| ↓→ | ㅟ | | |

**천지인 누적 합성 (HangulComposer.combineVowels):**
```
ㅣ + ㆍ = ㅏ        ㆍ + ㅣ = ㅓ        ㆍ + ㅡ = ㅗ        ㅡ + ㆍ = ㅜ
ㅏ + ㅣ = ㅐ        ㅓ + ㅣ = ㅔ        ㅑ + ㅣ = ㅒ        ㅕ + ㅣ = ㅖ
ㅏ + ㆍ = ㅑ        ㅓ + ㆍ = ㅕ        ㅗ + ㆍ = ㅛ        ㅜ + ㆍ = ㅠ
ㅑ + ㆍ = ㅏ        ㅕ + ㆍ = ㅓ        ㅛ + ㆍ = ㅗ        ㅠ + ㆍ = ㅜ
ㅐ + ㆍ = ㅒ        ㅒ + ㆍ = ㅐ        ㅔ + ㆍ = ㅖ        ㅖ + ㆍ = ㅔ
  ↑ base↔y **6쌍 전부 무한 토글**. 반드시 쌍으로 유지할 것 — 반쪽만 있으면
  `combineVowels` 가 nil 을 돌려 ㆍ 연타가 조용히 끊기고 커밋된다("ㅑㆍ" 증상,
  실기기 제보 2026-08-18). 근거: ㅗ↔ㅛ·ㅜ↔ㅠ 영상 H2 / ㅐ↔ㅒ·ㅔ↔ㅖ adb 실측
  2026-08-14 / ㅏ↔ㅑ·ㅓ↔ㅕ 실기기 제보. 가드 `test_dotToggle_everyBaseYPairRoundTrips`
ㅗ + ㅏ = ㅘ        ㅗ + ㅐ = ㅙ        ㅗ + ㅣ = ㅚ
ㅜ + ㅓ = ㅝ        ㅜ + ㅔ = ㅞ        ㅜ + ㅣ = ㅟ
ㅚ + ㆍ = ㅘ        ㅟ + ㆍ = ㅝ        (순정 adb 실측 — ㅢ+ㆍ는 순정이 옛한글 ㅡㅏ를 만들어 재현 안 함)
ㅡ + ㅣ = ㅢ        ㅘ + ㅣ = ㅙ        ㅝ + ㅣ = ㅞ
```

**dotPending (3-stroke ㆍ 시작):**
- ㆍ + ㆍ = pending(2)
- ㆍ + ㆍ + ㅣ = ㅕ
- ㆍ + ㆍ + ㅡ = ㅛ
- ㅇ + ㆍ + ㆍ + ㅣ = 여 (자음 + dotPending 누적 → 합성)

## 백스페이스 동작 (순정 실측 v1.8.x — 자소 단위, 영상 G5)
- `.choseongJungseong` (받침 없음) → `.choseong` (중성만 삭제, 초성 남김. "가"→"ㄱ")
  - 중성은 천지인 획 되감기 없이 **통째** 삭제 ("개"→"ㄱ", ㅐ→ㅏ 아님)
- `.complete` (받침 있음) → 받침만 제거 (한→하). 겹받침은 뒤쪽부터 (값→갑)
- `.dotPending` → ㆍ 카운트 1단계 감소
- `.standaloneVowel` → empty (남길 초성이 없으므로)
- **글자 단위 옵션 (v2.2.2 / 앱스토어 리뷰)**: `backspaceDeletesWholeSyllable` ON 이면
  `.choseongJungseong` → `.empty` (가→빈). 그 외 분기는 공통 — 받침은 여전히 먼저 떨어진다
  (한→하→빈). v2.0 이전 커밋 `089dfd0^` 의 동작 그대로. 컴포저 API 는
  `deleteBackward(wholeSyllable:)`, 뷰모델 `deleteBackward()` 가 설정을 읽어 넘긴다.
  **기본값을 바꾸지 말 것** — 순정 실측 정합 (`HangulComposerTests` / `KeyboardViewModelBackspaceUnitTests` 가드)

## 겹받침 오타 교정 (설정, 기본 꺼짐)
- `HangulConstants.doubleFinalTypos` 의 두 글자 조합만 고친다. 규칙으로 일반화하지 않는다('기록'·'파랗')
- **글자가 확정될 때** 판정한다. '다음 입력이 자음' 으로 하면 `밝스`(ㅂ→ㅄ 뒤 분리)를 놓친다
- `commitCurrent(fixingTypo:)` 는 사용자가 글자를 끝낸 입력만 `true` (`DoubleFinalTypoTests`)
