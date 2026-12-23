---
paths:
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlusKeyboard/Models/KeyboardMode.swift"
  - "MoaPlusKeyboard/Models/LayoutCustomization.swift"
  - "MoaPlusKeyboard/Utilities/KeyboardMetrics.swift"
  - "MoaPlusKeyboard/Views/ConsonantGridView.swift"
  - "MoaPlusKeyboard/Views/FunctionRowView.swift"
  - "MoaPlusKeyboard/Views/NumberPadView.swift"
  - "MoaPlusKeyboard/Views/SpecialCharacterLayerView.swift"
  - "MoaPlus/Settings/LayoutCustomizationView.swift"
  - "MoaPlusKeyboardTests/*Layout*"
  - "MoaPlusKeyboardTests/*SymbolPage*"
  - "MoaPlusKeyboardTests/*CheonjiinVowelKey*"
  - "MoaPlusKeyboardTests/FunctionRowWidth*"
  - "MoaPlusKeyboardTests/GlobeKey*"
  - "MoaPlusKeyboardTests/SpaceCursorRepeater*"
---

# 모드 · 레이아웃 · 기능행 · 기호 페이지 · 모음 키

## 모드 시스템
```swift
enum KeyboardMode {
    case korean              // 한글 입력 (자음+8방향 + 천지인 키)
    case english             // 영문 QWERTY (4행: 숫자/qwe/asd/shift+zxc+⌫)
    case symbolFromKorean    // 심볼 (123) — 한글 모드에서 진입
    case symbolFromEnglish   // 심볼 (123) — 영문 모드에서 진입
}
// toggleSymbol() — 123 ↔ letter
// toggleLetter() — 한↔영 (심볼 모드에서 누르면 letter로 복귀)

enum ShiftState {
    case off, on, locked
}
// 영문 모드에서만 활성. tap=on(single), double-tap=locked(caps)
// 한 글자 입력 후 .on → .off 자동 release
```

## 한글 레이아웃 (7-col × 4-row, 모든 row 동일 폭)
```
| col 0 | col 1 | col 2 | col 3 | col 4 | col 5 | col 6     |
|-------|-------|-------|-------|-------|-------|-----------|
|  ~    |  ㅃ   |  ㅉ   |  ㄸ   |  ㄲ   |  ㅆ   |  #        |
|  ^    |  ㅂ   |  ㅈ   |  ㄷ   |  ㄱ   |  ㅅ   |  ⌫       |
|  ;    |  ㅁ   |  ㄴ   |  ㅇ   |  ㄹ   |  ㅎ   |  ㅣ       |
|  *    |  ㅋ   |  ㅌ   |  ㅊ   |  ㅍ   |  ㅡ   |  ㆍ       |
```
- col 0 = sideWidth (sideKeyWidthRatio × centerKeyWidth, 기본 0.7)
- col 6 = sideWidth × 1.3 (그리드 정렬용 통일 폭)
- centerKeyWidth = (totalWidth - 8×spacing) / (sideRatio×2.3 + 5)
- 가운데 정렬 (좌우 마진 ~4pt at iPhone 14)

## 영문 레이아웃 (10-col × 4-row)
```
Row 0: 1 2 3 4 5 6 7 8 9 0       (10키, 롱탭→ ! @ # $ % ^ & * ( ))
Row 1: q w e r t y u i o p       (10키)
Row 2: a s d f g h j k l         (9키, 우측 1슬롯 여백)
Row 3: ⇧ z x c v b n m ⌫        (9키, shift+letter+backspace)
```
- 모든 키 균등 폭 (centerKeyWidth = availableWidth / 10)
- letter 키는 일반 색상, 숫자/shift/⌫ 는 functionKey 색상
- Shift on/locked 시 letter 키 표시 대문자 (ConsonantKeyView)

## Function Row
`[🌐] [123/한글] [한/영] [space (drag→커서)] [긋기 펑크] [⏎]`
- 지구본(🌐): **설정 토글 없이 `viewModel.canSwitchInputMode`(= iOS `needsInputModeSwitchKey`)만으로 표시**
  (v2.2.6, 리뷰 대응으로 최소 iOS 18 하향과 함께). iOS 26 아이폰은 시스템이 키보드 아래에 지구본 바를 그려
  `false` → 미표시(중복 방지). 아이패드·홈 버튼 아이폰·구버전 iOS 는 `true` → 항상 표시 — 예전 기본 OFF 토글은
  이 사용자들에게 키보드 전환 수단을 빼앗았다. `showGlobeKey` 저장 키는 호환용으로만 남음(렌더 미사용).
  `canSwitchInputMode` 기본 `false`, 익스텐션은 `KeyboardViewController` 가 `viewDidLoad` + **`viewWillAppear` 매회**
  밀어넣고(세션 중 변화 반영), 호스트 앱 미리보기는 `DeviceSafeArea.likelyNeedsGlobeKey`(아이패드 또는 앱 창
  하단 안전영역 0) 추정. 탭 → `KeyboardViewModel.switchKeyboard()` → `advanceToNextInputMode()`
- 기능행 4개 바디(default/longSpace/symbol/bimanual) 모두 자식 폭 합 == `effectiveTotalWidth` 여야 ⏎ 가 안 잘림. 자식 추가 시 간격 수도 함께 증가 — 지구본은 `globeReservedWidth`(폭+간격)를 **스페이스바에서만** 차감. 불변식은 `FunctionRowWidthTests` 가드
- 키보드 내림 키 (이슈 #51, v2.2.6): ⏎ **오른쪽** 맨 끝, 설정 `showDismissKeyboardKey`(기본값 = 아이패드 ON / 아이폰 OFF,
  `KeyboardSettings.defaultShowDismissKeyboardKey` 하나를 loadAll·resetAll·프로퍼티가 같이 씀). 폭 `dismissWidth` = 지구본의
  **0.8배** — 같은 폭이면 375pt + 지구본(홈 버튼 아이폰)에서 스페이스바가 한/영보다 좁아진다. 지구본처럼 **스페이스바에서만** 차감.
  한손 모드에서는 기능행 대신 빈쪽 띠의 세 번째 버튼(`keyboardContent(dismissKeyInRow: false)`). 탭 → `viewModel.dismissKeyboard()`
  (조합 확정) → 델리게이트 `hideKeyboard()` → `UIInputViewController.dismissKeyboard()` — 델리게이트 이름을 `dismissKeyboard` 로
  두지 말 것(상속 메서드와 혼동)
- 긋기 펑크: tap=`.`, ←=`?`, →=`!`, ↑=`,`, ↓=`.`
- Space 드래그: 8pt 임계값, 12pt/step → `moveCursor(by:)` (commitCurrent + abbreviation reset 후 proxy 커서 이동)
- Space 드래그 auto-repeat: 손가락이 바 폭의 **양끝 15%**(`edgeZoneFraction`, `value.location.x` 기준 — 절대 pt 아님, 작은 폰 대응) 구역에 들어가면 `SpaceCursorRepeater`(Timer, `[weak self]`+`RunLoop.common`) 가 그 방향으로 연속 이동. 가속 램프는 `KeyboardSettings.cursorRepeatSpeed`(0/1/2)→`cursorRepeatInterval`. 커서 상하(↑↓) 이동은 iOS 익스텐션 API 부재로 미지원(`adjustTextPosition(byCharacterOffset:)` = 가로 전용)
- 심볼 모드 전용 행: `[한글/ABC] [한/영] [#+= / 123] [space] [⏎]` — 페이지 토글이 **스페이스 왼쪽**(구 슬롯 B 위치), 긋기 펑크 대신 렌더

## 모음 키 동작 (`LayoutCustomization.vowelKeyBehavior`, v2.1.1 build 20 / 이슈 #25)
모음 키(`SlotBVowelKey`, 라벨 `ㅣㆍㅡ / 모음`)는 **두 곳**에 뜬다 — 스페이스 옆
슬롯 B(`slotB == .vowelKey`)와 확장형(`fullPackage`) 그리드 col 6 row 1 임베드.
확장형은 `slotB` 값과 무관하게 임베드하므로 동작 설정을 `SlotBPreset` 케이스로
넣으면 확장형에서 도달하지 못한다 — **반드시 별도 필드로 둘 것**.
- `.gestureMulti` (기본, 기존 동작) — tap=ㆍ + `GestureAnalyzer`/`VowelResolver`
  전체 파이프라인(8방향·멀티스트로크). **기본값을 바꾸지 말 것** — 업데이트만으로
  기존 사용자의 모음 키가 다른 자판이 된다 (`LayoutCustomizationTests` 가드)
- `.cheonjiin` (순정/삼성 모아키) — 분석기를 **아예 태우지 않고** 손 뗀 지점의
  **가로 순변위**만 본다: ← = ㅣ, → = ㅡ, 그 외(탭·↑·↓·임계 미만) = ㆍ.
  임계는 `swipeProfile.swipeLength.threshold(keyWidth:)` 재사용(기기 폭 비례).
  순정은 키 위에 `ㅣ · ㅡ` 3칸 팝업을 띄우고 손가락이 놓인 칸을 고르게 하는
  **선택기**라, 지나간 경로가 아니라 최종 위치가 결과다 — 획 시퀀스로 바꾸면
  "헤매다 가운데로 돌아오면 ㆍ" 가 깨진다 (`KeyboardViewModelCheonjiinVowelKeyTests`)
- 미리보기는 새 컴포넌트 없이 기존 `GestureOverlayView` 경로 재사용. 오버레이는
  `directions` 가 비면 그리지 않으므로 좌/우 확정 구간에서만 `[.left]`/`[.right]`
  한 획을 넣는다. 가운데(ㆍ)는 탭과 같은 상태 = 미리보기 없음
- 부수 효과: 순정 방식은 대각선을 안 쓰므로 `fourWayMode`(4방향 전용)와 공존한다.
  8방향 동작에서 클래식/확장형의 ㅣ/ㅡ 가 ↗/↘ 로만 들어와 막히던 제약이 사라진다

## 심볼 키패드 페이지 (2페이지)
- `KeyboardMetrics.symbolLayout(_:page:)` — page 0 = 숫자 + 상용 문장부호(왼쪽 열 `. , ' "`), page 1 = 괄호/통화/수학/타이포 기호. `symbolPageCount = 2`
- 상태: `KeyboardViewModel.symbolPage`(Int). `toggleSymbolPage()`가 `% symbolPageCount` 순환. 심볼 진입/이탈(`toggleSymbolMode`/`toggleLetterMode`) 시 항상 0 리셋
- 페이지 인지 리졸버: `activeLayout(for:layout:symbolPage:)` / `keyContent(...symbolPage:)` — 렌더(`KeyGridView.symbolPage`) + 탭(`handleSymbolModeTap`) + 롱프레스 모두 활성 페이지로 해석. 기존 2-arg 오버로드는 page 0 위임(하위호환)
- geometry(⌫ 위치/열 수)는 페이지 간 동일, 콘텐츠만 변경. classic11/fullPackage는 wide-⌫로 2셀 적어 `/`를 page 1에 배치(`°`·backtick 생략) — `/` 누락은 회귀이므로 `KeyboardMetricsLayoutTests.testSymbolPages_essentialCharsReachableForEveryPreset` 가드
