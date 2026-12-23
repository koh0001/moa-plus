---
paths:
  - "MoaPlusKeyboard/Utilities/KeyboardSettings.swift"
  - "MoaPlus/Settings/**"
  - "MoaPlusKeyboardTests/KeyboardSettings*"
  - "MoaPlus/ContentView.swift"
---

# 설정 저장소 · 전체 접근

## 설정 시스템
```
KeyboardSettings (싱글톤, App Group UserDefaults, ObservableObject)
├── gestureSettings: GestureSettings        (프로필 + 열별 보정 + columnCorrectionEnabled(기본 ON) + compoundVowelPath: 직각+세로왕복(기본)/세로왕복만)
├── themeSettings: ThemeSettings            (테마/투명도/햅틱)
│   ├── backgroundImageContentMode: .fill(기본, 기존 동작)/.fit  (배경 사진 맞춤, 이슈 #39)
│   ├── backgroundImageScale: Double        (배경 사진 크기 0.5~1.0, 5% 단위, 기본 1.0)
│   └── resolvedKeyBackground/KeyText/FunctionKeyBackground (커스텀 vs 프리셋)
├── secondaryKeyActions: [SecondaryKeyAction]  (한글 자음 19키 + 영문 숫자 10키)
├── shortcutExpansionStore: ShortcutExpansionStore
├── abbreviationEnabled: Bool               (약어 확장 마스터 토글)
├── abbreviationUndoOnBackspaceEnabled: Bool (확장 직후 백스페이스 되돌리기, 기본 ON)
├── abbreviationKeepConfirmSpaceEnabled: Bool (확정 스페이스를 결과 뒤에 남길지, 기본 ON
│                                             — 기호·엔터는 설정 무관 항상 유지)
├── abbreviationTriggerPolicy: .safe/.free  (신규 트리거 등록 제한 — 메인 앱 검증 전용)
├── periodOnDoubleSpaceEnabled: Bool        (더블 스페이스 → 마침표)
├── wordSuggestionEnabled: Bool             (단어 추천 바, 기본 OFF — 켜면 키보드가 후보 줄만큼 높아짐)
├── englishAutoCapitalizeEnabled: Bool      (영문 문장 첫 글자 대문자, 기본 OFF)
├── englishLongPressUppercaseEnabled: Bool  (영문 letter 롱프레스 = 대문자, 기본 ON)
├── layoutCustomization: LayoutCustomization (프리셋/슬롯/펑크 구성 + vowelKeyBehavior)
├── rememberLastKeyboardMode: Bool + lastKeyboardLetterMode: String (한/영 모드 복원)
├── clickSoundEnabled: Bool                 (독립 저장)
├── customClickSoundEnabled: Bool           (클릭 소리 종류, 기본 OFF = 기본음 1104. ON = 커스텀음, 전체 접근 필요)
├── customClickSound: CustomClickSound      (커스텀음 5종, 기본 .clicky 청축 — raw value 로 저장)
├── clickSoundVolume: Double                (커스텀음 음량 0.1~1.0, 기본 1.0 = 파일 그대로 — 기본음에는 적용 안 됨)
├── customClickSoundHeadphonesUseMediaVolume: Bool (이어폰에서도 커스텀음을 미디어 음량 방식으로, 기본 OFF = 무음 모드 지킴·작음)
├── longPressDelay: Double                  (0.2~1.0초)
├── sideKeyWidthRatio: Double               (0.15~1.0, 기본 0.7 정사각)
├── keyboardHeightScale: Double             (0.85~1.35, 기본 1.0 — 기기 기본 높이에 곱함)
├── keyboardAutoBottomInsetEnabled: Bool    (홈 인디케이터 구역 자동 회피, 기본 ON)
├── keyboardExtraBottomInset: Double        (자동 여백 위에 더할 추가 여백 0~34pt, 기본 0)
├── keyboardPlacement: KeyboardPlacement   (한손 모드 .full 기본/.left/.center/.right) + oneHandedWidthRatio (0.70~0.90, .center 0.80~0.96)
├── compactReturnKeyEnabled: Bool           (⏎ 를 키 한 칸 폭으로, 기본 OFF. 남는 폭은 스페이스바만 — 펑크 폭은 좁히기 전 ⏎ 기준)
├── showGlobeKey: Bool                      (v2.2.6 부터 렌더 미사용 — 지구본은 needsInputModeSwitchKey 로 자동)
├── consonantDiagonalDerivationEnabled: Bool (자음 대각선 진입 파생, 기본 OFF=순정 모아키)
├── cursorMoveBySpaceDragEnabled: Bool      (Space 드래그 커서 이동, 기본 ON)
├── cursorRepeatSpeed: Int                  (Space 드래그 양끝 연속 이동 속도, 0/1/2 기본 1)
├── autoBracketEnabled: Bool
├── returnToLettersAfterBracket: Bool       (기호 자판에서 괄호 탭 → 글자 자판, 기본 OFF. 탭 처리 중이라 toggleSymbolMode 를
│                                             부르지 않는다 — supersedeHeldGridKey 가 떼는 키를 한 번 더 확정함)
├── wordDeleteEnabled: Bool
├── backspaceDeletesWholeSyllable: Bool  (조합 중 받침 없는 글자를 한 번에, 기본 OFF=자소 단위)
├── wordDeleteDelay: Double
├── backspaceSpeed: Int                     (0=느림, 1=보통, 2=빠름)
├── showGesturePreview: Bool
├── showSecondaryHints: Bool
├── showDetailedHints: Bool
└── hintSize: Int                           (0=작게, 1=보통, 2=크게)
```

## 전체 접근

- **전체 접근 허용(Full Access)이 꺼지면 햅틱만이 아니라 App Group 자체가 막힌다.** Apple
  Extensibility Guide Table 8-1: open access OFF = "No shared container with containing app".
  즉 꺼진 사용자는 앱에서 바꾼 설정이 키보드에 **전혀** 전달되지 않는다 (리뷰 "테마 미적용",
  "클래식 설정했는데 모던", "햅틱 설정했는데 안 됨" 의 유력한 공통 원인. 개발 기기는 켜져 있어
  재현 안 됨). 따라서 **앱은 꺼짐을 감지할 수 없다** — 익스텐션이 `recordFullAccess(false)` 를
  써도 앱에 도달하지 않는다. v2.2.2 에서 조건부 배너를 만들었다 이 이유로 걷어냈다. 안내는
  홈 카드 4단계와 소리·진동 푸터에 **상시** 노출한다. `KeyboardSettings.fullAccessStatus` 는
  개발자 리포트·문의 메일 판독용: 키보드를 써 봤는데 `.unknown`(기록 없음)이면 꺼진 것이다
  (`KeyboardSettingsFullAccessTests` 가드). 이 값을 UI 조건으로 다시 쓰지 말 것
