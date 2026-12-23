# 모아+ (Moa+) - iOS 제스처 한글 키보드

제스처 기반 한글 입력 iOS 커스텀 키보드 앱.
모아키 방식 입력을 iOS에서 구현하고, 천지인 모음 합성/약어 확장/테마/롱프레스 보조입력/영문 QWERTY 등 생산성 기능을 확장한다.

> 원본: [ios-moaki](https://github.com/vkehfdl1/ios-moaki) by Jeffrey (Dongkyu) Kim (MIT License)

## 프로젝트 구조

```
moa-plus/
├── MoaPlus/                           # 메인 앱 (홈 + 설정 + 튜토리얼 + 연습)
│   ├── MoaPlusApp.swift               # @main 진입점
│   ├── ContentView.swift              # 홈 화면 (딥블루 그라디언트)
│   ├── Settings/
│   │   ├── SettingsMainView.swift            # 설정 루트 + .searchable (검색)
│   │   ├── SettingsCatalog.swift             # 검색 인덱스 + 증상 라우터 공용 카탈로그
│   │   ├── HelpView.swift                    # "이럴 때 어떻게 하나요" — 증상 → 설정 라우터
│   │   ├── KeyboardSettingsView.swift        # 키보드 설정 묶음 진입점
│   │   ├── LayoutCustomizationView.swift     # 레이아웃 프리셋/슬롯/4방향 모드/키 폭
│   │   ├── KeyboardSizeSettingsView.swift    # 높이 배율 + 지구본 토글 + 실시간 미리보기
│   │   ├── GestureSettingsView.swift         # 긋기 통합 설정 (입력 방식/각도/길이/열별 보정)
│   │   ├── GestureTestView.swift             # 라이브 시각화 테스트 (production resolver 사용)
│   │   ├── LongPressSettingsView.swift       # 롱프레스 매핑 편집/힌트/딜레이
│   │   ├── BackspaceSettingsView.swift       # 백스페이스 속도/단어 단위 삭제
│   │   ├── InputBehaviorSettingsView.swift   # 괄호 자동닫기/마침표/커서 드래그/모드 기억
│   │   ├── AbbreviationSettingsView.swift    # 단축어 CRUD
│   │   ├── AppearanceSettingsView.swift      # 테마/커스텀 색상/배경 이미지/키 투명도
│   │   ├── FeedbackSettingsView.swift        # 소리 · 진동 (햅틱/클릭 사운드 기본음·커스텀음 + 음량 + 미리듣기)
│   │   ├── SpecialCharSettingsView.swift     # ⚠️ 도달 불가 고아 화면 + 문구 오류 (HANDOFF §5)
│   │   └── AboutView.swift                   # 크레딧/라이선스/링크
│   ├── Practice/
│   │   ├── TypingPracticeView.swift          # 타이핑 연습 화면
│   │   └── TypingPracticeData.swift          # 33개 연습 항목 (천지인/영문/커서)
│   └── Tutorial/                      # 8단계 튜토리얼 (딥블루 테마)
│
├── MoaPlusKeyboard/                   # 키보드 익스텐션
│   ├── KeyboardViewController.swift   # UIKit 진입점 (아이폰 260pt × keyboardHeightScale)
│   ├── Engine/
│   │   ├── HangulComposer.swift       # 한글 조합 상태머신 (6 cases: empty/choseong/choseongJungseong/complete/standaloneVowel/dotPending)
│   │   ├── GestureAnalyzer.swift      # 제스처 방향 분석 (설정 연동, 열별 보정)
│   │   ├── VowelResolver.swift        # 방향→모음 변환 (커스텀 대각선 매핑)
│   │   └── AbbreviationEngine.swift   # Trie 기반 약어 확장 + backspace 복원 + resetBuffer
│   ├── Models/
│   │   ├── HangulJamo.swift           # 초/중/종성 enum (한글 멤버명: .ㄱ .ㅏ 등, Jungseong.ㆍ 포함)
│   │   ├── GestureDirection.swift     # 8방향 enum
│   │   ├── VowelPattern.swift         # 21개 모음 패턴 + PatternTrie (멀티 스트로크)
│   │   ├── SwipeProfile.swift         # 긋기 프리셋 + DirectionSector + DiagonalMapping
│   │   ├── ColumnGestureOverride.swift
│   │   ├── KeyboardMode.swift         # korean/english/symbolFromKorean/symbolFromEnglish 모드
│   │   ├── SecondaryKeyAction.swift   # 키별 롱프레스 매핑 (한글 자음 + 영문 숫자)
│   │   ├── ShortcutExpansion.swift    # 약어 데이터 + Store
│   │   └── ThemeSettings.swift        # 테마/CodableColor/ButtonTheme + resolved 색상
│   ├── ViewModels/
│   │   └── KeyboardViewModel.swift    # 입력 흐름 총괄 + 모드/Shift/커서 관리
│   ├── Views/
│   │   ├── KeyboardView.swift         # 메인 키보드 + 롱프레스 팝업 오버레이
│   │   ├── ConsonantGridView.swift    # 자음/모음/영문 그리드 (모드 분기)
│   │   ├── ConsonantKeyView.swift     # 개별 키 (테마/힌트/사이드/모음 미리보기/Shift 대문자)
│   │   ├── FunctionRowView.swift      # 하단 기능키 (한/영 + 긋기 + space drag)
│   │   ├── GestureOverlayView.swift   # 제스처 시각화
│   │   └── AbbreviationCandidateView.swift  # 약어 후보 바 + 단어 추천 바(WordSuggestionBarView)
│   └── Utilities/
│       ├── HangulConstants.swift      # composeSyllable (.ㆍ 가드)
│       ├── KeyboardMetrics.swift      # 한글/영문/심볼 layout + 모드별 keyWidth/centerKeyWidth
│       ├── KeyboardSettings.swift     # App Group 싱글톤 (isLoading 가드)
│       ├── GestureSettings.swift
│       ├── HapticManager.swift        # 설정을 매번 직접 읽음 (캐시 없음)
│       ├── ClickSoundPlayer.swift     # 클릭음 기본음(1104)/커스텀음 5종(CustomClickSound, 스피커 AVAudioPlayer / 이어폰 시스템 사운드)
│       └── BackgroundImageManager.swift
│
├── MoaPlusKeyboardTests/             # 유닛 테스트 23파일 (Composer/Gesture/Layout/Snapshot/SettingsCache + ViewModel: Cursor·CaretMove·Shift·VowelDrag·Abbreviation·Period·LongPress 등)
├── MoaPlusUITests/                   # UI 테스트 (설정 검색 · 증상 라우터). v2.1.2에서 CI 편입
├── scripts/
│   ├── add_target_membership.rb       # xcodeproj 자동 멤버십 추가 (메인 앱 ↔ 익스텐션)
│   └── make_click_sounds.py           # 커스텀 클릭음 5종 합성 → MoaPlusKeyboard/Resources/click_*.caf
└── docs/                             # 개발 문서
```

## 핵심 아키텍처

```
┌──────────────────────────────────────────────────┐
│ MoaPlus (메인 앱)                                  │
│   ContentView → 튜토리얼 / 설정 / 연습              │
│   ├── GestureTestView → production resolver       │
│   └── ↕ App Group (group.com.moaki.keyboard)     │
├──────────────────────────────────────────────────┤
│ MoaPlusKeyboard (키보드 익스텐션)                    │
│                                                  │
│   KeyboardViewController (UIKit)                 │
│        ↓                                         │
│   KeyboardView (SwiftUI) — mode-aware            │
│        ↓                                         │
│   KeyboardViewModel                              │
│        ├── keyboardMode: KeyboardMode (4 cases)  │
│        ├── shiftState: ShiftState                │
│        ├── HangulComposer (6-state machine)      │
│        │   └── dotPending → 천지인 누적            │
│        ├── GestureAnalyzer (방향 분석)             │
│        ├── VowelResolver (모음 trie)              │
│        └── AbbreviationEngine + resetBuffer       │
│              ↓                                   │
│   HapticManager → AudioToolbox → 출력             │
└──────────────────────────────────────────────────┘
```

## 빌드 및 테스트

최소 지원: **iOS 18.0** (v2.2.6 에서 26.0 → 18.0, 앱스토어 리뷰 요청). 18 이상이 필요한 API 는 쓰지 않는다 —
새 API 를 쓸 땐 `#available` 가드 또는 18 호환 대안을 쓸 것. iOS 18 실기기 키보드 동작은 미검증

```bash
# Xcode에서 열기
open MoaPlus.xcodeproj

# 빌드 (시뮬레이터)
xcodebuild -scheme MoaPlus -destination 'platform=iOS Simulator,name=iPhone 17'

# CLI 테스트 실행 (MoaPlusKeyboardTests + MoaPlusUITests)
xcodebuild test \
  -project MoaPlus.xcodeproj \
  -scheme MoaPlus \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# 유닛 테스트만 (빠름)
xcodebuild test ... -only-testing:MoaPlusKeyboardTests

# 로컬에서는 병렬 테스트를 끌 것 — 기본값이면 시뮬레이터 클론을 여러 대 띄워
# (실측 2026-09-29: 5대, 메모리 ~14GB, 스왑 포화) 다른 작업까지 멈춘다.
# 끝나면 xcrun simctl shutdown all 로 시뮬레이터를 내릴 것
xcodebuild test ... -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1

# UI 테스트만 — 유닛 테스트와 **다른 시뮬레이터**에서 돌릴 것
xcodebuild test ... -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:MoaPlusUITests
```

⚠️ **UI 테스트는 앱을 실행하고, 앱 실행은 App Group UserDefaults 에 기본값이 아닌
제스처 설정을 쓴다.** 유닛 테스트가 같은 저장소를 읽으므로 같은 시뮬레이터에서 UI
테스트를 먼저 돌리면 `KeyboardViewModelVowelDragTests` 등이 코드와 무관하게 깨진다.
CI 는 유닛 → UI 순서로 분리해 이 문제를 피한다. 로컬에서 오염됐다면
`xcrun simctl erase` 로 초기화할 것.

실기기: `Cmd + R` → 아이폰에서 설정 → 키보드 → 새 키보드 추가 → 모아+

**시뮬레이터에서 키보드 익스텐션 E2E (2026-10-22 확인, iPad Pro 13 · iPad mini / iOS 26.5)**: `simctl` 만으로는
서드파티 키보드를 못 띄우지만, UI 테스트가 설정 앱을 조작하면 된다 — 실기기가 없는 기기(아이패드) 확인용.
갓 설치한 직후엔 익스텐션이 아직 등록되지 않아 추가 목록에 모아+ 가 없다 — 앱을 한 번 띄웠다 닫고 시작할 것.
`XCUIApplication(bundleIdentifier: "com.apple.Preferences")` 로 일반 › 키보드 › `cells["KEYBOARDS"]`
(같은 이름의 화면 제목과 헷갈리므로 식별자로, 화면 전환이 끝난 뒤 `isHittable`) › "새로운 키보드 추가" › 모아+ 셀을 직접 탭
→ 앱 검색창 포커스 → 처음 추가하면 키보드 자리에 뜨는 "Quickly Change Keyboards" 안내는 접근성 트리에 없으니
좌표(하단 가운데)로 Continue → 지구본(없으면 `keyboards.buttons["emoji"]`)을 **길게 눌러** 목록에서 모아+ 선택
(짧게 누르면 최근 두 키보드만 오간다). 익스텐션 키의 `accessibilityLabel` 이 보이고 탭도 된다. 시뮬레이터 언어는 한국어. 스크린샷은 `-resultBundlePath` 후
`xcrun xcresulttool export attachments`. `hasKeyboardFocus` 는 키보드를 내린 뒤에도 true 로 남으니 판정에 쓰지 말 것.
임시 테스트는 커밋하지 않고, 끝나면 시뮬레이터를 erase. 실기기 고유값(안전영역·호스트별 신호)은 여전히 실기기 리포트로

CI: `.github/workflows/ci.yml`이 main 브랜치 push/PR/수동 트리거 시 GitHub Hosted Runner(`macos-15`)에서 위 명령을 자동 실행한다. 시뮬레이터는 iPhone 17 Pro → 17 → 16 Pro → 16 순서로 폴백 선택한다.

## 주의사항

### 필수 규칙
- `insertText()` 호출 전 `flushCommittedText()`로 확정 텍스트 획득 필수
- `KeyboardSettings.loadAll()`은 `isLoading` 플래그로 didSet 재저장을 방지 — 새 설정 추가 시 반드시 가드 포함
- App Group ID는 `group.com.moaki.keyboard` — 변경하면 기존 사용자 설정 소실
- `Jungseong` enum 멤버명은 한글 (`Jungseong.ㅏ`, `Jungseong.ㅣ`, `Jungseong.ㆍ` 포함)
- 신규 enum 케이스 추가 시 exhaustive switch 모두 점검 (`HangulComposer.State`, `KeyboardMode`, `FunctionalKeyType` 등)
- 익스텐션 핵심 파일 메인 앱 타겟에도 멤버십 추가 — `scripts/add_target_membership.rb` 사용 (Engine/, Models/, Utilities/ 일부)

### 아키텍처 제약
- iOS 키보드 익스텐션 메모리 한계 ~30MB
- `KeyboardViewController`는 UIKit, 나머지는 SwiftUI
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
- `HapticManager`는 `KeyboardSettings.shared.themeSettings`를 computed property로 매번 읽음.
  이벤트별 토글 판정은 `HapticManager.isEnabled(_:in:)` 하나(`HapticEventToggleTests`)
- **햅틱은 키를 누르는 순간 울린다** (이슈 #23). 입력 확정(손 뗄 때)이 아니다 — 긋기 키보드는
  press→release 간격이 길어 확정 시점에 울리면 반응이 늦게 느껴진다. 그리드 키는
  `gestureStarted`, 슬롯B는 `slotBVowelGestureStarted` 가 `keyPressFeedback()` 을 부르고,
  기능행 키는 `EnvironmentValues.keyPressFeedback`(KeyboardView.swift 정의)으로 주입받는다.
  **입력 메서드(`inputConsonant`/`inputSpace`/`toggleLetterMode` 등)에 햅틱을 되살리지 말 것**
  — 키 하나에 진동 두 번이 된다 (`KeyboardViewModelHapticTimingTests` 가드).
  백스페이스만 예외로 `deleteBackward()` 안에 남아 있다(자동 반복 틱마다 울려야 함).
  **레이어 전환 키(한/영 · 123/한글 · #+=/123)는 탭 햅틱 대신 레이어 전환 햅틱** (이슈 #41, 설정 "레이어 전환" —
  끄면 그 키는 진동 없음, 클릭 사운드는 그대로): `FunctionKeyView(pressFeedback: .layerSwitch)` → 환경 값
  `layerSwitchPressFeedback` → `viewModel.layerSwitchPressFeedback()` → 델리게이트 `triggerLayerSwitchFeedback()`.
  `FunctionRowView` 의 레이어 키는 `symbolToggleKey`/`letterToggleKey`/`symbolPageToggleKey` 로만 만든다.
  **롱키 팝업 햅틱**(설정 "롱프레스 팝업")은 팝업이 실제로 열린 순간 `inputLongPressNumber` 가 받았을 때 한 번
  (`triggerLongPressFeedback()`, 거른 타이머는 안 울림). v2.2.5 까지 이 두 토글은 호출부가 없어 아무 효과가
  없었다. 새 델리게이트 메서드는 **프로토콜 본문에** 선언할 것 — 확장 기본값만 두면 정적 디스패치로 컨트롤러
  구현이 불리지 않는다
- **라이트/다크 (이슈 #30)**: 밝은 버튼 프리셋(기본 그레이·블루 포인트·베이지)은 `presetDark*` 짝을 가진
  **동적 색**(`UIColor { traits in }`)이라 trait 만 바뀌면 스스로 바뀐다 — 색 캐시 재계산 불필요.
  동적 색은 프리셋별 `static` 팔레트로 **한 번만** 만든다(매번 새로 만들면 `Color` 비교가 달라져
  `KeyboardSettingsCacheTests` 가 깨진다). 어두운 프리셋·커스텀은 모드 무관. 설정의 테마 모드는
  `KeyboardViewController.applyAppearanceMode()` 가 **컨트롤러**의 `overrideUserInterfaceStyle` 에
  건다(자식 호스팅 VC 는 trait 를 부모 VC 에서 받으므로 뷰에 걸면 안 닿을 수 있음). v2.2.4 까지 이 설정은
  저장만 되고 키보드에 적용되지 않았다 (`ThemeDarkModeTests`)
- **키 눌림 표시 (리뷰 2026-09-28)**: 눌린 키는 투명도가 아니라 **반대쪽 키 색**(일반 키 → 기능키 색,
  기능키 → 일반 키 색)으로 바뀐다. 투명도만 낮추면 뒤 배경 `systemGray6` 이 키 색과 거의 같아 티가 안 난다.
  짧은 탭은 `KeyView.pressLinger` 로 뗀 뒤 0.08초 더 남긴다 — 연타 간격(~100ms)보다 길게 늘리지 말 것
- **배경 사진 맞춤 · 크기 (이슈 #39 / 앱스토어 리뷰 "배경 사진 크기 작게 안 됩니다")**: 크기·위치는
  `BackgroundImageLayout.displayRect` 하나가 정한다 — 기준(꽉 채우기 = 덮는 최소 배율, 전체 보이기 = 들어가는
  최대 배율) × `backgroundImageScale`(0.5~1.0 으로 잘라 씀), 종횡비 유지, 가운데, 영역 밖은 잘림.
  렌더는 `KeyboardBackgroundImageView`(KeyboardView.swift) 하나 — 익스텐션과 모든 앱 미리보기
  (`KeyboardPreviewView` → `KeyboardView`)가 같은 뷰다. 사진 밑에 `systemGray6` 를 깔아 덮지 않는 곳은 평소
  배경이 보인다 — 익스텐션은 컨트롤러 뷰가 원래 `systemGray6` 이라 꽉 채우기·100%(기본)는 예전과 같은 픽셀.
  맞춤·크기 변경은 **프레임만** 바꾼다: 이미지는 `cachedBgImage`(다운샘플본)를 `backgroundImageId` 가 바뀔 때만
  다시 읽는다 — 슬라이더마다 디코딩·리샘플하면 익스텐션 메모리(~30MB)를 위협한다.
  **한손 모드**: 배경은 띠까지 바깥 HStack 에서 한 번 그리되 사진은 띠를 뺀 **본체 기준**(`photoFocusInsets`).
  꽉 채우기는 크기를 표면 전체(띠 포함) 기준으로 두고 위치만 본체 쪽으로 민다 — 사진이 표면 이상이면 예전처럼
  가운데(100% 기본 = 띠 밑까지 덮는 예전 픽셀), 작으면 본체 가운데(표면 밖으로는 안 나감). 전체 보이기는 크기부터
  본체 기준이다 — 표면 기준이면 402pt·0.82(본체 329pt)에서 375pt 사진이 띠 밑으로 샌다.
  **안내 문구의 함정**: 자르기 화면이 사진을 **고정 비율 375:260** 으로 자른다. 실제 키보드 비율은 폰 폭
  (375~440pt)·높이 배율에 따라 달라 꽉 채우기는 그 차이만큼 더 자르고(440pt 폰 기본 높이 = 사진 높이 ~15%)
  전체 보이기는 그것만 되살린다 — 자를 때 뺀 부분은 어떤 설정으로도 안 돌아온다(다시 골라야 함). 외형 푸터·
  증상 라우터 문구를 이 사실과 맞출 것. "% 표시"는 `ThemeSettings.backgroundImageScalePercent`(잘라 쓴 값,
  NaN 에서 `Int(_:)` 크래시 방지)로만.
  `ThemeSettings` 는 손으로 쓴 `init(from:)`(확장)에서 모든 키를 `decodeIfPresent` — 합성 디코딩은 키 하나만
  없어도 통째로 실패해 `loadAll()` 이 테마·배경 사진을 `.default` 로 날린다. 새 필드는 `CodingKeys` 에도 넣을 것
  (`BackgroundImageFitTests` — `test_keyboardView_*` 는 실제 `KeyboardView` 를 사진 있음/없음으로 두 번 그려
  달라진 픽셀 상자로 테마 배선·한손 배치를 본다)
- **세로 라인별 보정 끄기 (리뷰 2026-09-16)**: `GestureSettings.columnCorrectionEnabled` = false 면 모든 열이
  중립값(회전 0°). 열별 `ColumnGestureOverride.isEnabled = false` 는 "기본 보정으로 복귀" 라 끄는 수단이
  아니다. 분석기는 열 보정을 `GestureSettings` 조회 함수로만 읽으므로 새 조회를 추가할 때도
  `columnOverride(forColumn:)` 를 거칠 것 (`ColumnCorrectionToggleTests`)
- **클릭 사운드 = 기본음 / 커스텀음 (사용자 제안 "소리가 너무 작음")**: 기본음(기본값) = `AudioServicesPlaySystemSound(1104)`
  — 음량 인자가 없어 조절 불가(`playInputClick`은 익스텐션에서 불안정). 커스텀음 = `ClickSoundPlayer`(`AVAudioPlayer` 3개 돌려 쓰기)
  + 소리 5종 `CustomClickSound`(청축·적축·무접점·노트북·타자기, 번들 `Resources/click_<raw>.caf`) + `clickSoundVolume`(0.1~1.0).
  재생 길목은 `ClickSoundPlayer.playKeyClick(custom:volume:)` 하나(`custom` nil = 기본음) —
  키보드(`playClickSoundIfEnabled`)와 설정 화면 미리듣기가 같이 쓰고, 커스텀이 실패하면(파일·세션) 1104 로 대신한다.
  키보드는 **전체 접근이 켜졌을 때만** 커스텀음(꺼지면 어차피 App Group 이 막혀 설정이 안 온다).
  세션 카테고리는 반드시 `.ambient` — 기본 `.soloAmbient`·`.playback` 은 키마다 호스트 앱 음악을 끊는다.
  세션 활성화(동기)는 `viewWillAppear` 의 `prepare()` 에서 미리, 소리는 내지 않는다(옛 무조건 예열을 걷어낸 이유).
  준비가 실패하면(통화 중 등) 다음 `prepare()` 까지 키마다 다시 시도하지 않는다 — 실패 동안은 기본음.
  **실기기 확인(iPhone 16 Pro, 2026-12-21)**: `AVAudioPlayer` + `.ambient` 는 미디어 음량을 따르고 음악과 섞이며 무음 모드에서
  스피커로는 안 나지만 **이어폰으로는 난다**(음악과 같음). 시스템 사운드(`AudioServicesCreateSystemSoundID`)로 낸 커스텀음은 이어폰까지
  무음 모드를 지켰지만 벨소리·미디어 음량 어느 쪽도 안 따르고 스피커에서 작았다. 그래서 **출력 경로로 나눈다** — 내장 스피커면 플레이어,
  그 밖(이어폰·블루투스·출력 없음)이면 시스템 사운드(`ClickSoundPlayer.prefersSystemSound`, 경로는 `routeChangeNotification` 때만 다시 읽음).
  시스템 사운드엔 음량 인자가 없어 음량은 샘플에 곱한 임시 파일(`tmp/click_<raw>_<퍼센트>.caf`, 100% 는 번들 파일)로 만든다.
  실기기 재확인(같은 날): 스피커 = 미디어 음량, 이어폰 + 무음 = 안 남, 경로 전환 즉시 — 됨. 이어폰 시스템 사운드는 **너무 작다**(파일은 이미
  1104 보다 신호가 ~10dB 큼 — iOS 가 정하는 크기). 무음 스위치를 읽는 공개 API 가 없어 "무음 지킴"과 "크게"는 같이 못 한다 → 설정
  `customClickSoundHeadphonesUseMediaVolume`(기본 OFF)을 켜면 이어폰도 플레이어(크고 미디어 음량, 무음에도 이어폰으로 남) — 사용자 결정.
  또 "미디어 음량 따라 너무 크게 오르내림" → 플레이어 음량에 `ClickSoundPlayer.mediaVolumeGain`(미디어 50% 위에서 2:1 압축, 100% = -12dB,
  `outputVolume` KVO)을 곱한다. 슬라이더는 직선 배율이면 위쪽 절반이 -6dB 뿐이라 "안 먹는 것 같다" 였다(진단 기록상 값은 정상 반영) —
  `KeyboardMetrics.clickSoundAmplitude`(제곱, 50% = -12dB)를 플레이어·이어폰 파일 둘 다 거친다. 기울기는 "한 칸 ≈ 3dB" 가정이라 이 압축·이어폰 옵션은 실기기 확인 대기. 연타 첫 키 지연은 "약간, 불확실" — 오디오 출력을 계속 켜 두면 줄지만
  배터리 때문에 하지 않기로 했다(사용자 결정 2026-12-21). 플레이어 음량은 1.0 위로 못 올려서 크기는 음원 파일이 정한다 — 음량
  기본값이 100%(파일 그대로)인 이유.
  소리는 **코드로 합성**한다(녹음 샘플 없음, 사용자 결정 2026-12-21) — `scripts/make_click_sounds.py` 가 5개 caf 를 다시 만든다
  (시드 고정, 피크 -1 dBFS, tanh 포화로 앞 30ms RMS 를 -8 dBFS 로 맞춤 — 노트북만 짧아서 -8.8). raw value = 저장값 = 파일 이름이라 바꾸면 기존 선택이
  기본으로 돌아간다. 길이 0.15초 미만·번들 포함은 `ClickSoundSettingsTests` 가드. 이름에 실제 제품명을 쓰지 말 것.
  새 파일 둘은 pbxproj 멤버십 예외에 있다 — 플레이어는 앱·테스트(컨트롤러가 두 타깃에서도 컴파일), 음원은 앱(미리듣기)
- **전체 접근 허용(Full Access)이 꺼지면 햅틱만이 아니라 App Group 자체가 막힌다.** Apple
  Extensibility Guide Table 8-1: open access OFF = "No shared container with containing app".
  즉 꺼진 사용자는 앱에서 바꾼 설정이 키보드에 **전혀** 전달되지 않는다 (리뷰 "테마 미적용",
  "클래식 설정했는데 모던", "햅틱 설정했는데 안 됨" 의 유력한 공통 원인. 개발 기기는 켜져 있어
  재현 안 됨). 따라서 **앱은 꺼짐을 감지할 수 없다** — 익스텐션이 `recordFullAccess(false)` 를
  써도 앱에 도달하지 않는다. v2.2.2 에서 조건부 배너를 만들었다 이 이유로 걷어냈다. 안내는
  홈 카드 4단계와 소리·진동 푸터에 **상시** 노출한다. `KeyboardSettings.fullAccessStatus` 는
  개발자 리포트·문의 메일 판독용: 키보드를 써 봤는데 `.unknown`(기록 없음)이면 꺼진 것이다
  (`KeyboardSettingsFullAccessTests` 가드). 이 값을 UI 조건으로 다시 쓰지 말 것
- **키보드 아래쪽 절반은 SwiftUI 제스처 인식이 ~0.75초 늦는다** (iOS 27 메일 제보, 실측 iPhone 16 Pro /
  iOS 27.0.1 / 2026-09-30). 터치 **도착**은 어디서나 ~20ms 인데 `DragGesture` 첫 `onChanged` 가
  y ≳ 130/260pt 에서 **751ms 고정**(위쪽 ~81ms) — 시스템 제스처 판정 대기. 탭·긋기는 멀쩡하고
  가만히 누르는 동작(롱프레스 팝업·백스페이스 꾹·누름 햅틱)만 밀린다. 해법 `EarlyTouch.swift`:
  호스팅 뷰의 `EarlyTouchRecognizer`(인식 안 함, 관찰만)가 키 프레임 레지스트리로 키를 찾아
  **누름 시작만** 먼저 한다(`.earlyPress`). 불변식: 시작은 한 번만(SwiftUI 쪽은 이미 눌린 상태면
  건너뜀 — 어기면 백스페이스·진동 두 번), 뗀 뒤 0.3초에도 SwiftUI 가 안 왔으면 입력 확정 없이
  정리(세대 번호로 연타 보호). **창 게이트의 `delaysTouchesBegan` 해제는 효과 없음**(실측으로 기각).
  재조사 시 `TouchLatencyProbe.isEnabled = true` 빌드 → 개발자 리포트 `[터치지연]` 줄 (`EarlyTouchTests`).
  **상시 진단**은 리포트의 `조기 터치` 줄(`EarlyTouchDiagnostics`, 이슈 #35 "아래쪽 롱키 대부분 1초") —
  조기 경로가 키를 찾으면 시작은 항상 SwiftUI 보다 먼저라, 그리드 `SwiftUI 먼저 (아래쪽 N)` > 0 = 놓친 누름.
  그 누름을 인식기가 본 최근 터치(같은 y)와 짝지어 가른다: 터치 못 받음(인식기 상태·창 게이트) /
  키 못 찾음(등록 누락 또는 좌표 어긋남 — `먼 곳` 어긋남 값과 등록 수) / 다른 키(낡은 키·좌표 한 칸 이하
  어긋남) / 같은 키(찾았는데도 안 먹힘). `도착 최대` 가 크면 터치 자체가 늦게 온 것, `아래쪽 롱키 팝업` 은
  터치부터의 실측(정상 ≈ 롱프레스 딜레이). 지연이 있었던 실행은 `조기 터치 (마지막 지연 기록)` 에 따로 남는다.
  2행(ㅁ~ㅎ)은 지연 경계(높이 100% 실측 y≈130/260)를 가로지른다(100%: 108~156pt, 91%: 96~139pt).
  제보(10/08): 3행도 늦고, 같은 2행에서 가장자리 ㅁ·ㅎ 는 늦고 가운데 ㄴㅇㄹ 은 가끔 빠름 — 시스템 지연
  구역이 가로선이 아니라 가장자리 쪽이 넓은 모양으로 보인다
- **UIKit 은 해제된 `UIInputViewController` 의 `view` 를 놓지 않는다** (이슈 #63·#64, 시뮬레이터 iOS 27.2 실측 — 빈 컨트롤러도 같음).
  키보드를 새로 만들 때마다 호스팅 뷰·뷰모델이 통째로(~3MB) 익스텐션 프로세스에 쌓였다(30회 재생성 50→125MB, 지금은 41MB 유지).
  그래서 `KeyboardViewController.deinit` 이 호스팅 뷰를 떼고, `EarlyTouchRegistry` 는 프로세스 전역이 아니라 **인식기마다 하나**다
  (환경 값 `earlyTouchRegistry` 로 키에 전달, 인식기 없는 앱 미리보기는 nil). 전역으로 되돌리면 조기 시작이 옛 키보드의 같은 자리
  키로 가서 진동이 두세 번 울리고, 지금 키는 늦은 SwiftUI 순서로 시작해 "없 → 엇ㅂ" 이 된다. 판독: 개발자 리포트 `조기 터치` 줄의
  `겹침`(0 이어야 정상)·`살아 있는 키보드 N개`·`남은 메모리`. 이슈 #28(기본 키보드로 바뀜)은 이 누수의 메모리 초과가 **유력하지만
  미확인** (`EarlyTouchIsolationTests`)
- Timer는 `[weak self]` + `RunLoop.main.add(forMode: .common)` 필수 (UI scroll lockup 방지)
- Combine sink (GestureTestModel 등)는 `[weak self]` 필수
- iOS 키보드 익스텐션 marked text 미지원 → `updateComposingText`가 delete+insert로 시뮬레이션. 커서 이동 전 `commitCurrent()` 필수
- 일부 호스트(SwiftUI `TextField` 등)는 커서 탭 시 `selectionDidChange`를 발화하지 않음 → `handleExternalCursorMove`만으로는 부족. 입력 시점 백스톱 `freezeComposerIfCaretMoved()`가 `inputConsonant`/`inputVowel`/`deleteBackward` 진입 시 `textBeforeCursor()`가 조합 글자로 끝나지 않으면 조합을 리셋 (필드 맨 앞 = before nil 포함). 단 before/after 컨텍스트가 둘 다 nil인 호스트(시큐어 필드, 컨텍스트 미구현 테스트 스텁)는 no-op — 이 백스톱을 우회하는 변경 시 v1.7.2 커서 탭 중복 삽입 버그 회귀 주의 (`KeyboardViewModelCaretMoveTests`)

### 영문 자동 대문자 — 호스트 신호의 함정 (v2.2.0 build 22 / 사용자 메일 제보)
`englishAutoCapitalizeEnabled`(기본 OFF). iOS 는 호스트 필드의 대문자화 의사를
서드파티 키보드로 **전달하지 않으므로** 직접 판정한다. 실기기 왕복으로 판정 근거를
세 번 갈아탔다 — 아래 셋은 실기기 호스트 앱에서 실측한 사실이다(당시엔 시뮬레이터에 키보드를 못 띄운다고 봤다.
지금은 UI 테스트로 띄울 수 있지만 — 위 "시뮬레이터에서 키보드 익스텐션 E2E" — 호스트별 신호는 실기기 기준).
**같은 함정을 다시 밟지 말 것.**
- **`textDocumentProxy.autocapitalizationType` 은 판정에 쓸 수 없다.** 평범한 빈
  입력창에서도 `.none` 이 온다(실측 `allows=false`, `kbType=0 autoCap=0`). 이걸 가드로
  쓰면 기능이 어디서도 안 켜진다. 대신 `keyboardType` + `textContentType` 으로
  이메일·URL·검색·숫자 필드만 제외한다
- **빈 입력창은 `documentContextBeforeInput` 이 `""` 가 아니라 `nil`** 이다
  (`textDidChange` 의 "필드가 비워졌나" 판정이 이미 같은 전제를 쓴다). `nil` 은 세 가지로
  갈린다 — 빈 문서(`hasText` false) / 문서 맨 앞(뒤 문맥은 옴) / 문맥 미제공(앞뒤 모두 nil,
  시큐어 필드). 앞 둘은 문장 시작, 마지막은 **판정 포기**. 뭉뚱그리면 빈 입력창에서
  영영 안 켜지거나(A1) 비밀번호 필드에서 대문자가 켜진다
- **호스트는 우리 자신의 삽입에 대해 `textDidChange` 를 발화하지 않는다.** 입력 메서드
  (`inputSymbol`/`inputSpace`/`deleteBackward`/`moveCursor` …)마다
  `scheduleAutoCapitalizationRefresh()` 백스톱이 필요하다. 또한 **콜백 안에서 바로**
  프록시를 읽으면 방금 넣은 문자가 아직 반영되지 않아(". " 가 "." 로 읽힘) 간헐 실패한다
  — 판정은 항상 **다음 런루프 틱**에서
- 롱프레스 대문자(`englishLongPressUppercaseEnabled`, 기본 ON)의 확정은
  `inputNumber` 가 아니라 `inputSymbol` 로 보낸다. `inputNumber` 는 대기 중 시프트를
  소비하지 않아 다음 탭까지 대문자가 되고("QUick") 약어 트라이에도 안 흘러간다
- 판독 경로: 설정 › 입력 기록 › 개발자 리포트의 **"자동 대문자"** 줄
  (`KeyboardViewModel.recordAutoCapitalizeDiagnostic`)

### 모드 시스템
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

### HangulComposer State (6 cases)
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

### 한글 레이아웃 (7-col × 4-row, 모든 row 동일 폭)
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

### 영문 레이아웃 (10-col × 4-row)
```
Row 0: 1 2 3 4 5 6 7 8 9 0       (10키, 롱탭→ ! @ # $ % ^ & * ( ))
Row 1: q w e r t y u i o p       (10키)
Row 2: a s d f g h j k l         (9키, 우측 1슬롯 여백)
Row 3: ⇧ z x c v b n m ⌫        (9키, shift+letter+backspace)
```
- 모든 키 균등 폭 (centerKeyWidth = availableWidth / 10)
- letter 키는 일반 색상, 숫자/shift/⌫ 는 functionKey 색상
- Shift on/locked 시 letter 키 표시 대문자 (ConsonantKeyView)

### Function Row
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

### 두 엄지 롤오버 (v2.2.5 build 29 / 이슈 #31·#32)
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

### 한손 모드 (v2.2.5 / 앱스토어 리뷰)
`KeyboardSettings.keyboardPlacement`(`.full` 기본/`.left`/`.right`) + `oneHandedWidthRatio`(0.70~0.90, 기본 0.82).
- `KeyboardView.body` 가 바깥 `GeometryReader` 에서 **전체 폭 기준**으로 아이폰 세로인지 판정하고, 본체
  (`keyboardContent`)를 좁힌 폭으로 그대로 그린 뒤 빈쪽에 띠(반대쪽 이동 / 전체 폭)를 붙인다. 그리드·기능행·
  팝업·오버레이는 주어진 폭을 따르므로 별도 분기가 없다
- `.coordinateSpace(name: "keyboardPreview")` 는 **좁힌 본체 안쪽**에 둘 것 — 긋기 시작점·오버레이·팝업이 이
  좌표계라 바깥에 두면 띠 폭만큼 어긋난다. EarlyTouch 키 찾기는 `.global` 이라 무관
- 배경은 한손 모드일 때 바깥에서 한 번만 그린다(`keyboardContent(drawsBackground:)`). 배경 사진은 띠 폭을
  `keyboardBackground(photoFocusInsets:)` 로 넘겨 본체 기준으로 놓는다(이슈 #39 — 위 "배경 사진 맞춤 · 크기")
- 폭 하한 0.70 = 375pt + 지구본 표시에서도 기능행이 맞는 선 (`OneHandedLayoutTests`). 하한을 내리면 이 테스트로 확인
- **가운데(`.center`, 좌우 여백 — 앱스토어 리뷰 2026-10)**: 띠 버튼 없이 양옆을 같게 비운다(사진도 양쪽 절반씩 `photoFocusInsets`).
  띠가 없어 내림 키는 **기능행에 남으므로** 폭 범위가 따로다(`centerWidthRatioRange` 0.80~0.96, 저장값 `oneHandedWidthRatio` 공유 —
  슬라이더·실제 폭 모두 `widthRatioBounds`). 0.70 에서는 375pt + 지구본 + 내림 키의 스페이스바가 키 한 칸보다 좁다(실측).
  키보드에서 빠져나오는 버튼이 없어 설정 화면에서만 바꾼다. 렌더 `KeyboardSnapshotTests.test_snapshot_centerPlacement`
- 이름을 손이 아니라 **위치**로 붙였다 — 긋기 프리셋 "오른손용/왼손용/양손용" 과 혼동(이슈 #31)
- 띠 버튼 변경은 전체 접근 OFF 면 App Group 에 못 써 다음 `loadAll()` 에서 원래 값으로 돌아온다.
  그래서 호스트 복귀(`NSExtensionHostDidBecomeActive`)의 `loadAll()` 은 `hasFullAccess` 일 때만 돈다 —
  OFF 에서 돌리면 제어 센터만 내렸다 올려도 띠가 풀린다 (`KeyboardHostActiveReloadTests`)
- 새 모델 파일은 메인 앱·테스트 타깃 멤버십 예외 목록에도 넣어야 한다(`scripts/add_target_membership.rb`
  FILES_TO_ADD — `xcodeproj` gem 이 없으면 pbxproj 의 두 `membershipExceptions` 에 직접 추가)

### 하단 여백 / 홈 인디케이터 회피 (v2.1.2 build 21 / 리뷰 제보: 스페이스바 → 홈 화면 이탈)
홈 버튼 없는 아이폰에서 기능행이 화면 맨 아래 홈 제스처 구역에 붙어, 스페이스를
누르다 홈으로 빠져나간다는 제보. 여백 = `(자동 ON ? 안전영역 : 0) + 추가 여백`
(`KeyboardMetrics.resolvedBottomInset`).
- **원 제보는 앱스토어 리뷰이고 개발 기기에서 재현되지 않는다.** iOS 26 아이폰
  실기기 확인(2026-08-21): 자동 ON/OFF 스크린샷이 완전히 동일 = 자동 여백 0pt.
  iOS 26 은 키보드 **아래에** 지구본·마이크 바를 직접 그려 우리 입력 뷰가 홈
  인디케이터 구역까지 내려가지 않기 때문이다. 즉 **여백이 필요 없는 환경에서는
  자동이 무동작**이고, 이게 의도된 동작이다 — 여기서 화면 크기로 34pt 를 추정해
  더했다면 필요 없는 빈 공간이 생겼을 것이다. 리뷰어의 구버전 iOS 에서는 안전영역이
  0 이 아니어야 자동이 먹는다(미확인). 안 먹으면 추가 여백 슬라이더가 확실한 해법
- **⚠️ 실측 판정 대기 중 (2026-08-21 기준).** 시뮬레이터에서는 서드파티 키보드를
  UI 조작 없이 띄울 수 없다(UI 테스트로는 가능 — "시뮬레이터에서 키보드 익스텐션 E2E"). 이 판정은 제보자 기기·iOS 의
  실측값이 필요하다. 판정에 필요한 값은
  `설정 › 입력 기록 › 개발자 리포트`의 "키보드 실측" 줄
  (`KeyboardViewController.recordGeometryDiagnostic`)에 남는다:
  - `bounds.h == constraint` → 요청한 높이가 곧 실제 프레임. **현재 구현이 맞다**
  - `bounds.h ≈ constraint + safeArea.bottom` → iOS 가 스트립을 위에 더 얹는 것.
    이 경우 컨테이너를 키우면 34pt 가 이중으로 들어가므로 **패딩만** 넣어야 한다
- 현재 결정: 자동 여백의 근거를 실측 `view.safeAreaInsets.bottom` 하나로 두고,
  화면 크기로 34pt 를 추정해 더하는 폴백은 **익스텐션 경로에 넣지 않는다** — 그 값이
  0 이라는 건 우리 뷰가 홈 인디케이터 구역까지 내려가 있지 않다는 뜻이라 추정치를
  더하면 헛돈다. (위 이중 계산 케이스는 이 논리로 커버되지 않으므로 검증이 필요하다.)
  `estimatedBottomSafeInset(...)` 은 익스텐션이 없는 **메인 앱**(`DeviceSafeArea`)의
  마지막 폴백 전용
- **메인 앱은 앱 창의 안전영역을 쓰면 안 된다.** 앱 창과 익스텐션의 값이 다르다 —
  iOS 26 에서 앱 창은 34pt, 익스텐션은 0pt. 앱 창 값으로 설정/미리보기를 그리면
  실제 키보드에 없는 여백을 있다고 표시한다. `DeviceSafeArea.bottomInset` 은
  익스텐션이 App Group 에 남긴 실측값(`measuredKeyboardBottomInset`)을 최우선으로 쓴다
- `viewSafeAreaInsetsDidChange` 는 값이 **바뀔 때만** 불린다. 처음부터 0 이고 계속
  0 인 환경에서는 한 번도 호출되지 않으므로, 실측 기록/반영을 거기에만 걸면 영영
  안 돈다 — `viewDidAppear` 에서도 `publishSafeAreaInset()` 을 부르는 이유
- 컨테이너 높이에 여백을 **더하는 동시에** `keyHeight(for:)` 입력에서 **빼야** 한다.
  한쪽만 하면 늘어난 높이를 키들이 흡수하고 기능행은 여전히 잘린다(약어 후보 바와
  동일한 실패 모드). 가드 `KeyboardBottomInsetTests`
- 높이 계산 지점이 셋이다 — `computedKeyboardHeight()`, `viewWillTransition`(인라인
  중복), `KeyboardView`. 하나라도 빠지면 회전/후보 바에서 어긋난다
- **아이패드 플로팅 키보드(폭 < 500pt)는 아이폰 기준**(`KeyboardMetrics.usesPadMetrics`, 앱스토어 리뷰 2026-11 "버튼이 홀쭉") —
  아이패드 높이를 쓰면 320pt 폭에 키가 길쭉해지고, 세로 분할을 켜 뒀으면 320pt 를 쪼갠다. 위 세 지점 + 분할 판정이 같은 함수를
  쓴다(한손 모드 판정은 실제 기기 종류 그대로 — 플로팅에서 한손이 켜지면 너무 좁다). 플로팅 전환은 `viewWillTransition` 을
  안 거칠 수 있어 `viewDidLayoutSubviews` 가 **폭이 바뀔 때만** 높이를 다시 잡는다. ⚠️ 실기기 미확인
- `extraBottomInsetRange` 상한 34pt 는 자동이 무동작일 때 **수동만으로** 홈 제스처
  구역을 전부 비울 수 있게 하는 탈출구다. 좁히지 말 것

### 모음 키 동작 (`LayoutCustomization.vowelKeyBehavior`, v2.1.1 build 20 / 이슈 #25)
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

### 심볼 키패드 페이지 (2페이지)
- `KeyboardMetrics.symbolLayout(_:page:)` — page 0 = 숫자 + 상용 문장부호(왼쪽 열 `. , ' "`), page 1 = 괄호/통화/수학/타이포 기호. `symbolPageCount = 2`
- 상태: `KeyboardViewModel.symbolPage`(Int). `toggleSymbolPage()`가 `% symbolPageCount` 순환. 심볼 진입/이탈(`toggleSymbolMode`/`toggleLetterMode`) 시 항상 0 리셋
- 페이지 인지 리졸버: `activeLayout(for:layout:symbolPage:)` / `keyContent(...symbolPage:)` — 렌더(`KeyGridView.symbolPage`) + 탭(`handleSymbolModeTap`) + 롱프레스 모두 활성 페이지로 해석. 기존 2-arg 오버로드는 page 0 위임(하위호환)
- geometry(⌫ 위치/열 수)는 페이지 간 동일, 콘텐츠만 변경. classic11/fullPackage는 wide-⌫로 2셀 적어 `/`를 page 1에 배치(`°`·backtick 생략) — `/` 누락은 회귀이므로 `KeyboardMetricsLayoutTests.testSymbolPages_essentialCharsReachableForEveryPreset` 가드

### 천지인 합성 규칙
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

### 백스페이스 동작 (순정 실측 v1.8.x — 자소 단위, 영상 G5)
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

### 설정 시스템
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
├── keyboardPlacement: KeyboardPlacement   (한손 모드 .full 기본/.left/.right) + oneHandedWidthRatio (0.70~0.90)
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

### 순정 모아키 입력 스펙 (기준 — 2026-08 영상 실측으로 확정)
출처: `docs/moakey_ios_custom_docs/assets/03_gesture_angle_reference.png` + **관찰 영상 40편 판독**.
판독 전문(`docs/MOAKEY_VIDEO_FINDINGS.md`)과 작업 핸드오프(`docs/HANDOFF.md`)는 **로컬 보관
문서로 저장소에 추적되지 않는다** — 클론한 머신에는 없을 수 있다. 아래 요약이 실질적 기준이다.
- 자음 8방향 단독: `↑=ㅗ ↓=ㅜ →=ㅏ ←=ㅓ`, `↖↗=ㅣ`, `↙↘=ㅡ` (17회 예외 없음)
- 복합모음 **방향 조합**: `ㅘ=↑→` `ㅝ=↓←` `ㅚ=↑↓` `ㅟ=↓↑` `ㅐ=→←` `ㅔ=←→` `ㅛ=↑↓↑` `ㅠ=↓↑↓` `ㅑ=→←→` `ㅕ=←→←` `ㅙ=↑→←` `ㅞ=↓←→` + **자음 키에서도 `ㅒ=→←→←` `ㅖ=←→←→` 성립** + **세로 체인 `ㅘ=↑↓→` `ㅙ=↑↓→←`** (팝업 체인 고→괴→과→괘 실측). **ㅛ(↑↓↑)·ㅠ(↓↑↓) 뒤 왕복은 몇 번이든 무시**
  — v2.2.5 까지 있던 `ㅠ=↑↓↑↓` 는 근거 팝업 "뵤→뷰" 를 확인한 녹화(A8~A13·D3·E1·E2·R7)에서 찾지 못했고(A9 ㅂ ↑↓↑ = 뵤) 갤럭시 사용자 메일 제보
  (2026-10-28, "위아래 여러 번 왕복해도 요 유지")와 어긋나 v2.2.6 에서 뺐다. 갤럭시 adb 재측정 없이 되살리지 말 것
  (`MoakeyVideoVerifiedSpecTests.testVerticalChain_repeatedRoundTripsAfterYo_staysYo`, `DeviceMeasuredTailRegressionTests.test_repeatedVerticalRoundTrips_keepYoAndYu`)
- **첫 획 재해석 (v1.8.x 도입)**: 순정은 첫 대각선 획을 8방향 잠정 분류 후 **후속 획이 오면 실제 각도의 4방향으로 재해석**한다 — ↗ 왕복=ㅐ(리뷰 "ㅐ 방향 다름"의 원인이었음), ↖↘=ㅔ, ↙↑↓=ㅠ. 단 ↙↗/↘↖ 반전은 천지인 ㅡ+ㅣ=ㅢ 우선. 구현: `finalizeGestureDetailed()`의 firstStrokeCardinal + `VowelResolver` 2-pass(간선 수 비교, 동률=기존 해석). `MoakeyVideoVerifiedSpecTests` 가드 — **변경 시 순정 이탈 주의**
- 판정 모델(실측): 단일 획 방향 = net 변위 벡터(꼬리 레버리지 없음), 최소 획 길이 문턱(키폭의 ~0.3~0.45), turn ≥60° 분리 / ≤55° 흡수, 속도 무관(뗄 때까지 획 누적·즉시 재판정), 트라이 밖 획은 유효 최장 접두사로 무시
- **adb 정밀 측정 (2026-08-14, 갤럭시 S22+ 터치 주입)**: 되돌림 등록 하한 = **42px = 키 너비 150px의 28%** (41px 미등록/42px 등록, 진입 150/300px 무관 = 절대 임계 → `reversalThresholdRatio` 0.70), ㅓ/ㅣ 경계 = 22°/23° 사이(22.5° 정합), 첫 획 4방향 재해석 = 45° 옥탄트 정합(55~65° 정밀 입력은 수직 — S3 영상의 60°=수평은 수기 오차), ↘↖ 반전 = ㅢ 우선(50~65° 전부), ㅐ↔ㅒ·ㅔ↔ㅖ ㆍ토글 확증
- `resolveConsonantDiagonalVowel`(대각선 진입 후 천지인 파생)은 v1.7에 추가한 확장. **반전 획(↙↗=ㅢ)만 순정에도 존재**(트라이가 이미 처리) — 나머지 대각선+카디널 파생은 순정 미확인 + v1.7 오타 원인(리뷰 3건)이라 `consonantDiagonalDerivationEnabled` **기본 OFF 유지**
- 단독 대각선(↗=ㅣ ↘=ㅡ)은 트라이가 처리하므로 이 설정과 무관 — 클래식/확장형의 유일한 ㅣ/ㅡ 경로라 절대 깨면 안 됨
- **복합모음 경로 옵션 (v2.2.1 build 23 / 이슈 #29)**: `GestureSettings.compoundVowelPath`.
  `.rightAngleAndVertical`(기본) = 위 스펙 그대로, `.verticalOnly` = 직각 4패턴(↑→ ↑→← ↓← ↓←→)만
  뺀 트라이. 제보 로그 `↑86(89°) ↗33(74°) ⇒ ㅘ` 가 원인 — 분석기가 ↗ 꼬리를 별도 획으로 등록하면
  `normalizeTrailingStroke` 가 수직 뒤 같은 수직성분 대각선을 →로 접어 `↑→=ㅘ` 가 성립하고, 방향 전환
  거리 보정(+15pt)으로는 33pt 꼬리를 못 막는다. 구현: 직각 패턴은 `VowelPattern.rightAnglePatterns`
  로 분리, 트라이 두 벌(`patternTrie`/`verticalOnlyPatternTrie`)을 `trie(for:)` 로 고른다. 리졸버는
  제스처 시작마다 `KeyboardViewModel` **2곳**(`gestureStarted` 자음 키 / `slotBVowelGestureStarted`)이
  주입한다 — 긋기 실시간 테스트의 모음 표시도 이 뷰모델의 미리보기(`ingestKeyboardPreview`)에서
  오므로 별도 주입이 필요 없다(`GestureTestModel.resolver` 는 판정에 쓰이지 않는 잔재).
  주입 줄을 지워도 리졸버 단위 테스트는 통과하므로 E2E 가드
  `test_e2e_reporterTrace_*` 로 잡는다. ㅡ 전용 키는 `applySecondaryStroke(path:)` 에서
  같은 규칙 + 이 모드에서만 ㅚ+→=ㅘ / ㅟ+←=ㅝ 체인(원래 ㅡ 키는 ↑↓→ 가 ㅚ 에서 멈춤).
  **기본값을 바꾸지 말 것**, 새 패턴을 추가할 때는 직각 여부에 따라 배열을 골라 넣을 것
  (`CompoundVowelPathTests` 가드)

### 휘어진 한 획 재해석 (v2.2.4 / 메일 제보 "오타→오티")
- 분석기의 획 분리는 실제 꺾인 각도가 아니라 **방향 구역 간 각도(45° 단위)** 로 판정한다. 그래서
  29°→8° 로 21° 만 휜 획도 ↗→ 두 획이 된다. 리졸버(`VowelResolver.resolve`)는 첫 획 재해석
  (`firstStrokeCardinal`)이 **바로 다음 획과 같은 방향**이면 휘어진 한 획으로 보고, 간선 수 동률에서
  버린 획이 적은 재해석을 고른다 (↗→ = ㅏ, ↖← = ㅓ). 이 조건 없이 "버린 획 적은 쪽" 만 쓰면
  ↙↑→ = ㅢ 특성화가 ㅔ 로 깨진다(실측). 가드 `CurvedFirstStrokeTests`
- **짧은 이어짐 (v2.2.6 / 같은 제보자 재제보)**: 재해석은 두 번째 조각이 키폭 0.6배 이상일 때만
  켜진다(`reinterpretMinSecondStrokeRatio`, 손 떼는 꼬리 방지). 휜 획의 나머지가 짧으면(20~26pt)
  꺼져 `↙30 ←26 →59 = ㅡ`(네→느), `↗37 →26 = ㅣ`(가→기)가 남았다. 두 번째 조각이 재해석 방향과
  **같을 때만**, 첫 조각부터 꺾임 45° 이내로 이어진 조각들의 합벡터를 그 열 섹터로 다시 분류해
  재해석 방향이 나오면 켠다(`isShortCurvedContinuation`). 결과 = 같은 궤적을 곧게 그은 판정
  (ㅣ↔ㅗ, ㅡ↔ㅜ 경계도 같은 규칙). 이어진 조각을 **전부** 합칠 것 — 1·2번만 합치면 흔들려 그은
  ↗ 가 → 로 넘어간다(`test_e2e_shortContinuation_sumsWholeRun_notFirstTwo`; 제보 로그의
  `↗21 →28 ↗52` = "키" 는 1·2번 합 22° 도 1열 ↗ 안이라 이 가드가 못 된다). 다른 방향 꼬리(↙ 뒤 ↑→)는 0.6 기준 그대로.
  곧은 조각으로는 이 분할이 재현되지 않아(첫 조각부터 → 로 잡힘) 테스트는 휘는 경로로 재생한다
  (`CurvedFirstStrokeTests.test_e2e_report1006_*`)
- **세로 시작 휘어진 획 (메일 제보 2026-11, "대각선 ㅣ 가 와로")**: 위 재해석의 반대쪽. 가파르게 시작한 ↗ 가
  `↑ + ↗` 로 나뉘면 `normalizeTrailingStroke` 가 ↗ 를 → 로 접어 ↑→ = ㅘ 였다(↖ = ㅗ, ↘ = ㅜ, ↙ = ㅝ 도 같은 경로).
  분석기 `mergingCurvedVerticalStart` 가 **조각이 둘뿐**이고 첫 조각이 ↑/↓, 둘째가 그 옆 대각선, 실제 꺾임 ≤
  `curvedVerticalStartMaxTurn`(35°)이면 합벡터 한 획으로 열 섹터에 다시 분류한다. 확정(`normalizeSegments` 끝)과 미리보기
  (`getDirections`·`currentFirstStrokeCardinal`) 둘 다 거친다 — 한쪽만 넣으면 그리는 동안 "와" 였다가 "이" 로 확정된다.
  35° 는 휜 호(16~30°)와 꺾은 모서리(이슈 #29 `↑42 ↗88` 38~42° — 합치면 1열에서 "모" 가 아니라 "미",
  `testPronouncedDiagonalTurnIsPreserved` 45°) 사이다. `curvedRunMaxTurn`(45°)을 재사용하지 말 것.
  세 조각 이상(↑↗→ 둥근 모서리, 큰 갈고리 ↑↗←)도 대상 아님. 일반 인접 병합으로 넓히지 말 것 — ↑↓ 뒤 아래로
  처진 →(↘)가 ↓ 에 합쳐져 ↑↓→ = ㅘ 가 ㅚ 로 깨질 수 있다(추론, 미실측) (`CurvedFirstStrokeTests.test_e2e_steepStart*`).
  35° 는 합성 궤적으로 맞추고 실기기에서 확인했다(iPhone 16 Pro, 2026-11-11: ↗↖ = ㅣ, ↘↙ = ㅡ, ↑→ = ㅘ 유지).
  제보에서 와 가 남으면 긋기 테스트 획별 각도로 다시 잴 것
- 오타 후보 표시: 긋기 로그 직후 첫 입력이 백스페이스면 `GestureDebugLog.markLastLineDeleted()`
  가 줄 끝에 `✗지움`. 대기 플래그 `KeyboardViewModel.typoMarkPending` 은 다른 입력 메서드마다
  해제한다 — 새 입력 메서드를 추가하면 해제 줄도 넣을 것 (`KeyboardViewModelTypoMarkTests`).
  ✗ 는 **첫 백스페이스 직전 줄**에 붙는다 — 여러 글자를 지웠으면 실제 틀린 줄은 그 앞이다.
  판독은 지운 뒤 다시 친 줄과 비교할 것 (10/06 리포트에서 분석기 오타 2건 모두 ✗ 한 줄 앞)

### 긋기 노이즈 처리 (GestureAnalyzer)
- `directionMagnitudes`는 획이 이어지는 동안 **실제 길이로 갱신**된다(`strokeOriginPoint` 기준). 등록 시점 변위만 담으면 모든 비율 판정이 임계값을 "직전 획 길이"로 착각한다
- 후행 노이즈 트림은 **절대 크기(`edgeNoiseCap`) + 직전 획 대비 비율(`trailingNoiseRatio` 0.4)** 를 함께 보고, 꼬리가 여러 조각일 수 있어 반복 제거. 절대 크기만 쓰면 ㅒ/ㅖ/ㅙ/ㅞ의 짧은 마지막 획이 잘려 얘→야, 왜→와 회귀 발생 (`GestureOverDetectionCharacterizationTests` 가드)

### 대각선 모음 매핑 (기본값)
```
↖ ↗ = ㅣ,  ↙ ↘ = ㅡ  (설정에서 변경 가능)
```
모음 제스처 전체 표: [README.md](README.md) 참조

**6방향 프리셋** (`SwipeMode.sixWayRight` ↗ㅣ↙ㅡ / `.sixWayLeft` ↖ㅣ↘ㅡ, 사용자 메일 제안):
분류기 수정 없이 **섹터 데이터만으로** 60°×6 타일링 — 중심은 45° 격자 유지, 카디널 좌우 폭
45°/15° 비대칭, 끈 대각선 폭 0. 살아 있는 대각선 쌍의 매핑은 ㅣ/ㅡ 로 강제(끈 쪽은 유지). 카디널 `halfWidth` 는 22.5 로 둘 것(STEP1 이 넓힌 쪽 판별에 씀).
프리셋 피커는 `SwipeProfile.applyingPreset` 로 **섹터까지** 쓴다(v2.2.2 까지 오른손/왼손은 라벨만
바뀌고 미적용이었다). 각도 편집기에서 손대면 `.custom`. 가드 `SixWaySectorTests`

**"비활성" 매핑 (이슈 #42)**: 끈 대각선은 **단독 획으로 모음을 만들지 않는다**. 그 대각선으로
시작하는 멀티 스트로크(↘↖=ㅢ, ↙↗=ㅢ, ↘↑=ㅢ)는 그대로 성립한다.
v2.2.5 까지 ↗/↘ 를 꺼도 ㅣ/ㅡ 가 들어갔다 — `normalizedDirection` 이 끈 대각선을 원시 방향 그대로
넘기고 트라이에 단독 `↗=ㅣ` `↘=ㅡ` 노드가 있어서다(↖/↙ 는 루트 노드가 없어 `match` 가 그 획만 건너뛰었고,
그 바람에 끈 ↙ 의 ↙↗=ㅢ 가 ㅗ 로 깨졌다). 지금은 `normalizedDirection` 이 끈 대각선을 **기본 매핑과 같은
노드**(위 = ↗, 아래 = ↘)로 보내 멀티 스트로크를 기본과 똑같이 맞추고, 단독 획만 아래 가드가 거른다.
그래서 끈 ↙ 쪽으로 기울어 그은 ↓↑ 도 끄지 않았을 때처럼 ㅢ 다(↙↑ = ㅢ, 사용자 결정 2026-10-16 — "끄면 ↙ 로
시작하는 획은 건너뛴다" 로 되돌리면 ↙↗ = ㅢ 가 다시 깨진다).
트라이 노드는 지우지 말 것 — 단독 획은 `resolveDirectDiagonal` 이 트라이보다 먼저 처리하지만, 꼬리가 붙은
↗↙=ㅣ·↖ 가 ↗ 로 접히는 정규화 경로·↘↖=ㅢ 가 이 노드를 지난다. 대신
`VowelResolver.matchExcludingDisabledDiagonal` 이 "첫 획이 끈 대각선이고 매칭이 첫 노드에서
끝남"(`consumedCount == 1`)이면 **그 첫 획만 빼고 나머지 획을 다시 맞춘다** — ↖/↙ 의 건너뛰기와 같은
결과라 네 대각선이 한 규칙이다(↗←=ㅓ 는 ↖←, ↘↓=ㅜ 는 ↙↓ 와 같음 — 정규화가 같은 노드로 보내므로 끈 ↗/↖, 끈 ↘/↙ 는 꼬리가 같으면 결과가 같다). 모음만 지우면 ↗ 노드는 자식이 없어
뒤 획까지 통째로 무입력이 됐다(리뷰 반영). 첫 획 재해석은 이 결과와 비교되므로 ↖/↙ 와 똑같이 간선을 더
많이 따라갔거나 휘어진 한 획 동률일 때만 이긴다(↗↙ 왕복=ㅐ·휘어진 ↗→=ㅏ 유지, 가파른 ↗←=ㅓ).
판정은 **원래 첫 획**의 매핑으로 — 정규화된 첫 획으로 보면 ↖(ㅣ) 가 ↗ 로 접힌 경우를 끈 ↗ 로 오인한다.
적용 경로는 `resolve`(자음 키 확정 `handleKoreanModeGesture`·긋기 테스트 최종 결과 `resolvedPreviewVowel`·
슬롯 B 확정 `slotBVowelGestureEnded`)와 `peekVowel`(`gestureMoved`·`slotBVowelGestureMoved` 미리보기).
`resolveSingleStroke` 는 슬롯 B 가 멀티 스트로크 파이프라인으로 옮긴 뒤 프로덕션 호출처가 없고(끈 대각선은
정규화 폴백이 이미 nil), `hasPotentialMatch` 도 테스트 전용이다. 자음 대각선 파생
(`consonantDiagonalDerivationEnabled`, 기본 OFF)을 켜면 자음 키는 `resolveConsonantDiagonalVowel` 이
멀티 스트로크를 먼저 가로채고 이 매핑을 보지 않는다 — 네 대각선 공통이라 그대로 둔다.
6방향 프리셋은 매핑이 아니라 섹터 폭 0 으로 끄므로 무관. 가드 `GestureSettingsApplyTests`

**4방향 전용 모드의 회전 (이슈 #42)**: 설정 화면은 4방향에서 "각도·방향 설정은 적용되지 않습니다" 라며
프리셋·방향 설정·전체 회전을 끈다. 그래서 인식기는 `SwipeProfile.effectiveAxisRotation`(4방향이면 0)
을 쓴다 — v2.2.5 까지는 저장된 `axisRotation` 을 계속 빼서 보이지 않는 값만큼 사분면이 기울었다.
저장값은 지우지 않는다(4방향을 끄면 돌아옴). **열별 회전은 유지** — 세로 라인별 보정 섹션은 4방향에서도
켜져 있고 자체 토글(`columnCorrectionEnabled`)이 있다. 섹터 폭·빈 각도 처리는 원래 4방향 분기
(`GestureDirection.from` 의 `fourWay`)가 무시한다. 열 회전까지 더한 최종 회전은
`GestureSettings.recognizerRotationOffset(forColumn:)` 한 곳에서 계산하고 인식기(`GestureAnalyzer`)와 긋기
실시간 테스트(`GestureTestModel.rotationOffset`)가 같이 쓴다. 열별 보정 미리보기
(`DirectionPieChart.columnCorrectionSlices`)는 편집 중인 열 회전 값을 받으므로 `effectiveAxisRotation` 만
더한다. 회전을 새로 읽는 곳도 `axisRotation` 을 직접 쓰지 말 것

### 단어 추천 (메일 제보 2026-11, 설정 `wordSuggestionEnabled` 기본 OFF)
- 후보 소스는 iOS 내장 `UITextChecker.completions(..., language: "ko_KR"/"en_US")`. `availableLanguages` 에 한국어가
  **없는데도** ko_KR 완성어가 자모 단위로 동작한다(안 → 아니·아니면, 감ㅅ → 감사…) — 문서에 없는 동작이라 OS 업데이트로
  바뀔 수 있다(`KeyboardViewModelWordSuggestionTests` 가 비면 여기부터 의심). `guesses`(오타 후보)는 실기기 iOS 27 에서
  빈 배열 — 오타 보정 소스로 못 쓴다(시뮬레이터에서는 나와서 속기 쉽다)
- **메인 스레드 전용**(`NS_SWIFT_UI_ACTOR`) — 백그라운드로 빼지 말 것. 실기기 실측(iOS 27.2.1, 재부팅 직후 포함): 언어별
  첫 호출 ~100ms, 이후 ~7ms, 메모리 +2MB. 첫 호출은 `warmedUpSuggestionLanguages` 로 키보드 등장·한/영 전환 때 미리 치른다
- 갱신 길목은 컨트롤러 `scheduleWordSuggestionRefresh()` **하나**(다음 런루프 틱, 키 하나에 여러 번 와도 한 번). 모든 글자
  변경이 컨트롤러의 프록시 호출(`insertText`/`deleteBackward`/`updateComposingText`/`moveCursor`)을 지나므로 거기서 부르고,
  호스트 편집(`textDidChange`)·캐럿 탭(`selectionDidChange`)·`viewDidAppear`·`$keyboardMode` 가 나머지를 덮는다.
  뷰모델 입력 메서드마다 넣지 말 것
- 바는 설정이 켜져 있으면 후보가 없어도 **상시** 자리를 차지한다(사용자 결정 — 후보 유무로 여닫으면 매 키마다 높이가 출렁임).
  높이 조건은 `KeyboardViewModel.isCandidateBarVisible`(약어 후보 ∨ 단어 추천) 하나 — 뷰 그리드 배분과 컨트롤러
  `observeCandidateBar` 의 `combineLatest` 가 같은 식이어야 기능행이 안 잘린다. 둘 다면 약어 후보가 그 자리를 쓴다
- 입력란 제외(이메일·URL·숫자·비밀번호)는 `hostAllowsAutoCapitalization()` 재사용. 기호 모드는 바 유지·후보 없음
- 선택(`acceptWordSuggestion`): `commitCurrent()` → 약어 버퍼 리셋 → 캐럿 앞 단어(끝에서 이어진 글자 + 안쪽 아포스트로피,
  don't) 길이만큼 지움 → 단어 + 공백. 조합 확정을 빼면 다음 자음이 지운 글자 자리에서 이어 조합된다.
  **글자를 지우기 전 가드 셋**(리뷰 반영 — 빼면 남의 글자를 지운다): ① 고를 때 캐럿 앞 단어가 후보를 만든 단어
  (`suggestionSourceToken`)와 같아야 함 — 캐럿 탭을 알리지 않는 호스트(SwiftUI TextField)에서 낡은 후보가 다른 단어를
  바꾼다 ② 캐럿이 단어 중간이면 후보 없음("hel|lo" → "hello lo") ③ 선택 영역이 있으면 후보 없음(첫 삭제가 선택을 지움,
  델리게이트 `hostHasSelection()` — 프로토콜 본문 선언)
- 추천 뒤 자동 공백에 `. , ! ?` 가 오면 공백을 거둔다(`pendingSuggestionSpace`, `inputSymbol` 한 곳 — 문장부호는 모두 여기로 온다).
  다른 글자를 치면 다음 refresh 가 이 대기를 지운다
- 바 자리 판정(`updateWordSuggestionBarVisibility`, 사전 조회 없음)은 `viewWillAppear` 에서 높이 계산 **전에** 동기로 —
  비동기 갱신에만 맡기면 키보드가 뜬 뒤 한 번 더 커진다. `$keyboardMode` 구독은 `dropFirst` — 첫 값까지 받으면 첫 화면 전에
  사전 첫 호출이 돈다
- 호스트 앱 미리보기(`previewMode`)에는 바가 안 뜬다 — 설정 화면 높이 미리보기는 추천 줄을 반영하지 않는다

### 약어(단축어) 트리거 매칭 규칙
- **엔진 트라이는 개수가 아니라 스토어가 조금이라도 바뀌면 다시 만든다** — 개수만 보면 편집·활성화 토글·삭제+추가가 떠 있는 키보드에 안 닿았다. 뷰모델이 `$shortcutExpansionStore` 를 구독해(willSet 발행이라 **받은 값**을 쓸 것) 다음 키 전에 반영한다 (`KeyboardViewModelAbbreviationReloadTests`)
- 구분자는 두 종류다. **경계 구분자**(`" "` `"\n"`)는 버퍼를 리셋하고, **내용 겸 확정
  구분자**(`.` `,` `!` `?` `;` `:`)는 버퍼에 누적되면서 확정 판정도 트리거한다. 덕분에
  `.ㅎㅌ` `ㅏ..` 같은 기호 트리거가 성립한다
- **트리거에 공백은 넣을 수 없다** — 스페이스가 확정 신호를 겸하면 짧은 트리거가 긴 트리거를
  가로채고(`ㅋ` vs `ㅋ ㅋ`) 삭제 개수 규칙이 갈라진다. 등록 UI에서 차단
- 매칭은 ①버퍼 전체 정확 매칭 → 실패 시 ②**최장 접미** 매칭 순. 접미 매칭은 **내용 구분자를
  포함한 트리거로 한정**한다. 이 제한을 풀면 평범한 `ㅎㅌ` 가 "안녕ㅎㅌ" 끝에서도 터져
  기존 사용자가 전부 깨진다 (`testExpansion_plainTrigger_doesNotFireMidWord` 가드)
- 영문 트리거는 **대소문자를 구분하지 않는다**(트라이 키를 소문자로 접어 넣고 조회도 접어서
  한다, `AbbreviationEngine.foldCase`). 자동 대문자가 문장 첫 글자를 `H` 로 만들면 소문자로
  등록한 `hi` 가 영영 안 터지는데, 영문 단축어는 대부분 문장 첫 단어(`hi` `thx` `btw`)라
  두 기능을 함께 켠 사용자에게는 기능이 통째로 죽는다. iOS 순정 텍스트 대치와 같은 규칙이다.
  한글은 대소문자가 없어 무변화 (`testExpansion_englishTrigger_isCaseInsensitive` 가드)
- 지울 길이는 **매칭된 트리거** 기준이다. 버퍼 길이로 지우면 접미 매칭에서 앞 글자를 먹는다
- 확장 직전 `textBeforeCursor()` 가 트리거로 끝나는지 확인하고, 아니면 **확장을 포기**한다.
  델리게이트가 `Bool` 을 반환해 엔진이 되돌리기 상태를 세우지 않도록 한다 — 포기했는데
  엔진만 "확장함" 으로 남으면 사용자가 누른 구분자가 삼켜진다
- 확정 구분자를 결과 뒤에 남길지는 `abbreviationKeepConfirmSpaceEnabled` 가 정하는데
  **스페이스에만 적용**한다. 기호는 사용자가 의도한 문장부호, 엔터는 줄바꿈/전송이라 빼면
  입력을 삼키는 셈이다. 이 설정을 끄면 되돌리기 삭제 길이도 `replacement.count` 로 줄어야
  한다 — 안 넣은 구분자를 넣은 것으로 계산하면 앞 글자를 한 자 더 먹는다
  (`testBackspace_afterExpansionWithoutConfirmSpace_restoresTrigger` 가드)
- **iOS 텍스트 대치 (`systemTextReplacementEnabled`, 기본 OFF — 앱스토어 리뷰 2026-10)**: 키보드가 `requestSupplementaryLexicon` 으로
  받은 항목을 엔진에 합친다(`viewWillAppear` 마다, 완료는 메인으로 넘김). 앱은 이 목록을 읽을 방법이 없다 — 화면에 안 나온다.
  연락처 이름(입력 = 결과)·공백 든 단축키·대소문자 중복은 뺀다. **사용자 단축어가 이긴다**(꺼 둔 것 포함, 대소문자 무시) —
  같은 트리거가 트라이 한 노드에 둘이면 자동 확장이 후보 고르기가 된다. `applyExpansionStore` 의 같음 비교는 **합친 결과**로 —
  스토어만 비교하면 늦게 온 렉시콘·토글 변경이 트라이에 안 닿는다. 변환 항목은 받을 때 한 번만 만든다(매번 만들면 UUID 가
  달라 그 비교가 매 키 실패). 단축어 마스터 토글이 꺼지면 같이 꺼진다 (`KeyboardViewModelTextReplacementTests`)
- 등록 제한(`abbreviationTriggerPolicy`)은 **메인 앱 UI 전용**이다. 엔진에 길이 필터를 넣으면
  이미 등록된 1글자 단축어가 죽는다(소급 적용 없음)

### 커서 이동 / 약어 리셋 패턴
```swift
func moveCursor(by offset: Int) {
    guard offset != 0 else { return }
    commitCurrent()                     // 미확정 글자 freeze
    abbreviationEngine.resetBuffer()    // stale trie state 제거
    delegate?.moveCursor(by: offset)    // proxy.adjustTextPosition
}
```

### 신규 입력 추가 시 체크리스트
1. `HangulComposer.State` 또는 `KeyContent` 새 케이스 추가했나? → 모든 `switch` exhaustive 점검
2. `KeyboardSettings`에 새 옵션 추가했나? → `isLoading` 가드 + `loadAll()` 로드 라인 + 디스크 저장 키 모두 추가.
   **`loadAll()` 에서는 직접 대입하지 말고 `assign(\.foo, ...)` 헬퍼를 쓸 것** — 값이 같은데도
   재대입하면 `@Published` 가 발행돼 무관한 설정 하나에 키보드 트리 전체가 재구성된다
3. `Jungseong` 새 멤버 추가했나? → `Jungseong.allCases` 영향, `HangulConstants.composeSyllable` 가드 확인
4. 메인 앱(GestureTestView 등)에서 익스텐션 코드 사용? → `scripts/add_target_membership.rb`로 타겟 멤버십 추가
5. SwiftUI View가 무거운 클래스 인스턴스 보관? → `ObservableObject` wrapper + `@StateObject` 패턴 권장

## Bundle ID

| 타겟 | Bundle ID |
|------|-----------|
| 메인 앱 | `kr.koh0001.moa-plus` |
| 키보드 | `kr.koh0001.moa-plus.keyboard` |
| App Group | `group.com.moaki.keyboard` (변경 금지) |

## GBrain Configuration (configured by /setup-gbrain)
- Engine: pglite
- Config file: ~/.gbrain/config.json (mode 0600)
- Setup date: 2026-05-08
- MCP registered: yes (user scope)
- Memory sync: full
- Current repo policy: read-write

## GBrain Search Guidance (configured by /sync-gbrain)
<!-- gstack-gbrain-search-guidance:start -->

GBrain is set up and synced on this machine. The agent should prefer gbrain
over Grep when the question is semantic or when you don't know the exact
identifier yet. Two indexed corpora available via the `gbrain` CLI:
- This repo's code (registered as `gstack-code-<repo>` source).
- `~/.gstack/` curated memory (registered as `gstack-brain-<user>` source via
  the existing federation pipeline).

Prefer gbrain when:
- "Where is X handled?" / semantic intent, no exact string yet:
    `gbrain search "<terms>"` or `gbrain query "<question>"`
- "Where is symbol Y defined?" / symbol-based code questions:
    `gbrain code-def <symbol>` or `gbrain code-refs <symbol>`
- "What calls Y?" / "What does Y depend on?":
    `gbrain code-callers <symbol>` / `gbrain code-callees <symbol>`
- "What did we decide last time?" / past plans, retros, learnings:
    `gbrain search "<terms>" --source gstack-brain-<user>`

Grep is still right for known exact strings, regex, multiline patterns, and
file globs. The brain auto-syncs incrementally on every gstack skill start.
Run `/sync-gbrain` to force-refresh, `/sync-gbrain --full` for full reindex.



## Vault 자동 캡처

Vault 경로: `/Users/koh/vault` (additionalDirectories 등록 필요)

### 기록 조건
다음이 발생하면 즉시 `vault/inbox/`에 노트를 남길 것:
- 기술 선택이 확정됐을 때 (A 대신 B를 쓰기로 함 + 이유)
- 30분 이상 막힌 문제가 해결됐을 때 (증상 → 원인 → 해법)
- 환경/인프라 사실이 새로 확인됐을 때 (포트, 경로, 제약)
- 다른 프로젝트에도 적용될 패턴을 발견했을 때

### 기록 방식
- 파일명: `inbox/YYYY-MM-DD-주제.md`
- frontmatter에 `source: auto`, `status: draft` 필수
- 20줄 이내. 결정/원인/해법만. 과정 서술 금지
- 작성 후 `→ vault 기록: <파일명>` 한 줄만 알리고 작업 계속

### 금지
- `inbox/` 외의 폴더에 직접 쓰지 말 것
- 세션당 최대 3개. 초과 시 기존 노트에 병합
- 확신이 없거나 아직 검증 안 된 것은 기록하지 말 것
<!-- gstack-gbrain-search-guidance:end -->
