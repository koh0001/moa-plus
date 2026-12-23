---
paths:
  - "MoaPlusKeyboard/Utilities/KeyboardSettings.swift"
  - "MoaPlusKeyboard/ViewModels/KeyboardViewModel.swift"
  - "MoaPlusKeyboard/Views/ConsonantGridView.swift"
  - "MoaPlusKeyboard/Views/ConsonantKeyView.swift"
  - "MoaPlusKeyboard/Views/KeyboardView.swift"
  - "MoaPlusKeyboard/Views/FunctionRowView.swift"
  - "MoaPlusKeyboard/Models/SecondaryKeyAction.swift"
  - "MoaPlus/Settings/LongPressSettingsView.swift"
  - "MoaPlus/Settings/EditSecondaryKeyView.swift"
  - "MoaPlusKeyboardTests/*LongPress*"
  - "MoaPlusKeyboardTests/*Rollover*"
---

# 키 누름 · 롱키 · 두 엄지 롤오버

## 롱키 팝업과 콜백

- 롱프레스 팝업은 KeyboardView 최상위 ZStack에서 렌더링 (z-order 클리핑 방지)
- **롱키 출력 (이슈 #37)**: 그대로 떼면 들어가는 글자 = `SecondaryKeyAction.effectivePrimary`
  (설정의 롱프레스 출력, 공백 제거 — 비면 첫 후보). v2.2.5 까지는 (괄호 자동 닫기 ON 이면 닫는 괄호를
  거른) 첫 후보가 들어가고 출력은 무시됐다. 팝업 후보는 **`effectiveCandidates(filteringClosingBrackets:)` 하나에서만** 만든다(맨 앞 =
  출력, 나머지 공백·중복 제거) — 뷰모델·오버레이(`KeyboardView.popupDisplayCandidates`, 다시 거르지
  않음)·전체 후보 힌트·설정 화면이 모두 이것을 쓴다. 괄호 자동 닫기의 닫는 괄호 필터
  (`SecondaryKeyAction.closingBrackets`, 문자 모드만)는 **출력을 절대 빼지 않는다**. 그리드 트리거는
  `KeyGridView.longPressBinding` — 한글은 자음 키 + 고정표(`KeyboardMetrics.longPressNumbers`)가 nil 이
  아닌 자리만(고정표 = 문/대체값), 트리거 없는 칸은 힌트도 없다. 기존 사용자 일회성 이전:
  `loadAll()` 의 `migrateLongPressPrimaryIfNeeded()`(플래그 `longPressPrimaryMigrated`) 가 출력이 기본값
  그대로(또는 공백뿐)인데 예전에 들어가던 글자가 다른 키(= 후보 순서를 바꿔 결과를 고른 사용자)의 출력을
  그 글자로 옮기고, 출력을 고쳤는데 힌트가 **기본값** 그대로인 키(= 제보자 상태: ㅈ 힌트 7 · 출력 @)의
  힌트를 새 출력으로 맞춘다 (`SecondaryKeyAction.migratingForPrimaryOutput`). 편집 화면(`applyingEdit`)은
  지금 저장된 출력과 비교해 힌트를 따라가게 하므로 이 둘째 경우는 이전에서만 고쳐진다. "예전에 들어가던
  글자" = 비어 있지 않은 첫 후보이되 **저장된** 괄호 자동 닫기가 켜져 있으면 닫는 괄호를 건너뛴 것
  (ㄴ `> . }` → `.` 유지), 남는 게 없으면 기본 출력 그대로. 이 설정은 프로퍼티가 아니라 저장소에서 읽는다
  — 이전이 `autoBracketEnabled` 대입보다 먼저 돈다. `resetAll()` 은 이 플래그를 되돌리지 않는다 (`KeyboardViewModelLongPressTests` / `LongPressPrimaryOutputTests`)
- **롱키 콜백은 키 위치를 함께 넘긴다 (이슈 #40)**: `inputLongPressNumber(_:row:column:)`·
  `updatePopupSelection(row:column:translationX:)`·`confirmPopupSelection(row:column:)`·`lockShift(row:column:)`.
  타이머·드래그·뗌은 키 뷰마다 따로 오고, 앞 키가 롤오버·레이어 전환으로 먼저 정리된 **뒤에도** 온다.
  뷰모델은 지금 눌린 그리드 키(`isActiveGridKey` — 활성 키이고 롤오버 기록에 없음)의 것만 받는다. 위치 없는
  옛 시그니처로 되돌리면 "ㅈ 누른 채 ㄱ → ㅈ9(ㄱ 사라짐)", "ㅈ 누른 채 123 → $", "앞 키 뗌이 새 키 팝업을 지움"
  이 되살아난다. 후보는 누를 때 잡은 `activeKeyContent`·`activeKeyMode` 로 `KeyGridView.longPressBinding` 에서
  만든다(타이머 시점의 모드로 다시 찾지 말 것). `inputLongPressNumber` 는 `Bool` — 키 뷰는 **`true` 일 때만**
  `showNumberPopup` 을 세운다(먼저 세우면 거절된 키의 뗌이 `onPopupRelease` 로 빠져 `gestureEnded` 가 롤오버
  기록을 못 지운다). 한/영·123·#+= (`toggleLetterMode`/`toggleSymbolMode`/`toggleSymbolPage`)는 모드를 바꾸기
  **전에** 눌린 그리드 키를 롤오버와 똑같이 지금 레이어로 확정(팝업이 떠 있으면 확정 없이 닫음)하고
  롤오버 기록에 넣는다 — 예전에는 그 키의 뗌·롱키가 새 레이어의 같은 칸으로 해석됐다(`LongPressKeyIdentityTests`).
  이 셋과 롤오버는 `supersedeHeldGridKey()` 하나를 부른다. **`activeKey` 를 바꾸는 곳은 팝업 주인을 지켜야 한다**
  — 팝업은 주인 키가 활성일 때만 닫히므로, 그리드 키를 정리하지 않고 `activeKey` 를 바꾸면 팝업이 다음 키 위에
  남고 다음 롤오버가 그 팝업 때문에 키를 확정 없이 버린다. 그래서 슬롯 B 모음 키는 누를 때
  (`slotBVowelGestureStarted`, 분석기 초기화 **전**) 눌린 그리드 키를 같은 함수로 정리하고, 뗄 때는
  `activeKey` 가 아직 자기 것(-1,-1)일 때만 지운다(`releaseSlotBActiveKey` — 모음 키를 누른 채 누른 그리드 키의
  팝업을 지키려고). `resetGestureState`(백그라운드 등) 뒤 다른 키가 눌렸으면 앞 키는 롤오버 기록에도 없다 —
  그 키의 이동·뗌은 `isStaleGridKey` 로 버린다(`gestureEnded` 에서는 새 키의 억제 플래그 검사보다 **먼저**).
  이 문은 슬롯 B(-1)를 막지 않는다 — 그리드 키 → 모음 키 롤오버의 그리드 키 뗌을 버리면 글자가 빠진다

## 두 엄지 롤오버 (v2.2.5 build 29 / 이슈 #31·#32)
뷰모델의 긋기 상태(`activeKey`·`gestureAnalyzer`)는 **하나뿐**이다. 앞 키를 떼기 전에 다른 그리드 키가 눌리면
`gestureStarted` 가 `supersedeActiveGesture` 로 앞 키를 **그때까지의 자기 획**으로 먼저 확정하고 `supersededKeys`
에 넣는다. 그 키의 늦은 `gestureMoved(row:column:to:)`·`gestureEnded`·`cancelGesture` 는 버린다. 그래서 그리드는
이동·취소에도 **(row, column) 을 넘겨야** 한다 — 위치 없는 `gestureMoved(to:)` 를 그리드에서 다시 쓰면 제보
"는 → 너ㅡㄴ"(앞 키 손가락 흔들림이 새 키 위치에서 시작한 ←225pt 긋기로 읽힘)가 되살아난다.
롱프레스 팝업이 떠 있던 앞 키는 확정하지 않고 리셋. 슬롯 B(`activeKey.row == -1`)는 별도 파이프라인이라 **앞 키로서는**
제외한다 — 모음 키를 누른 채 그리드 키를 눌러도 모음 키는 확정되지 않는다(두 키가 분석기 하나를 같이 쓰는 기존 동작,
미해결). 반대로 그리드 키를 누른 채 모음 키를 누르면 그리드 키를 롤오버로 확정한다(이슈 #40 리뷰).
가드 `KeyboardViewModelRolloverTests` (수정을 끄면 "너ㅡㄴ"/"네" 재현). 롱키·팝업 콜백과 레이어 전환도 같은
규칙을 따른다 — 위 "롱키 콜백은 키 위치를 함께 넘긴다 (이슈 #40)" 참조
