# 모아+ (Moa+) - iOS 제스처 한글 키보드

제스처 기반 한글 입력 iOS 커스텀 키보드 앱.
모아키 방식 입력을 iOS에서 구현하고, 천지인 모음 합성/약어 확장/테마/롱프레스 보조입력/영문 QWERTY 등 생산성 기능을 확장한다.

> 원본: [ios-moaki](https://github.com/vkehfdl1/ios-moaki) by Jeffrey (Dongkyu) Kim (MIT License)

## 프로젝트 구조

| 폴더 | 역할 |
|---|---|
| `MoaPlus/` | 메인 앱. 진입점 `ios_moakiApp.swift`(`@main`), 홈 `ContentView.swift` |
| `MoaPlus/Settings/` | 설정 화면. `SettingsCatalog.swift` 가 설정 검색과 증상 라우터(`HelpView.swift`)의 공용 목록 |
| `MoaPlus/Practice/` · `MoaPlus/Tutorial/` | 타이핑 연습 · 튜토리얼 |
| `MoaPlus/Views/` | 첫 실행 레이아웃 선택 · 새 기능 안내 창 |
| `MoaPlusKeyboard/` | 키보드 익스텐션. UIKit 진입점 `KeyboardViewController.swift` |
| `MoaPlusKeyboard/Engine/` | 한글 조합 · 긋기 분석 · 모음 판정 · 약어 확장 |
| `MoaPlusKeyboard/Models/` | 자모 · 모드 · 긋기 프리셋 · 테마 · 레이아웃 데이터 |
| `MoaPlusKeyboard/ViewModels/` | `KeyboardViewModel.swift` — 입력 흐름 총괄 |
| `MoaPlusKeyboard/Views/` | 키보드 화면. `KeyboardView` → `ConsonantGridView`(그리드) → `ConsonantKeyView`(키), `FunctionRowView`(기능행) |
| `MoaPlusKeyboard/Utilities/` | 설정 저장소 · 치수 계산 · 햅틱 · 소리 · 조기 터치 |
| `MoaPlusKeyboard/Resources/` | 커스텀 클릭음 `click_*.caf` (`scripts/make_click_sounds.py` 가 만든다) |
| `MoaPlusKeyboardTests/` · `MoaPlusUITests/` | 유닛 테스트 · UI 테스트(설정 검색 · 증상 라우터 · 세로 라인별 보정) |
| `scripts/` · `docs/` | 타깃 멤버십 추가 · 클릭음 합성 · 리뷰 수집 스크립트 / 개발 문서 · 개인정보 페이지 |

`MoaPlus/Settings/SpecialCharSettingsView.swift` 는 ⚠️ 도달 불가 고아 화면이고 문구도 틀렸다 — 참고하지 말 것.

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
- Timer는 `[weak self]` + `RunLoop.main.add(forMode: .common)` 필수 (UI scroll lockup 방지)
- Combine sink (GestureTestModel 등)는 `[weak self]` 필수

## 기능별 규칙 — 고치기 전에 해당 파일을 읽을 것

자세한 규칙과 이유는 `.claude/rules/` 에 기능별로 나눠 두었다. Claude Code 는 각 파일의 `paths` 에 맞는 소스를 읽을 때
자동으로 불러오지만, **자동으로 뜨지 않았어도 아래 기능을 건드리면 먼저 연다.** `KeyboardViewModel.swift` 와
`KeyboardView.swift` 는 거의 모든 기능이 지나가므로 고치는 부분을 이 표에서 찾는다. 다른 도구를 쓰는 AI 도 이 표를 따른다.

오른쪽 칸은 되돌리면 고친 버그가 되살아나는 것 중 대표만 적었다. 이유와 나머지는 파일에 있다.

| 기능 | 규칙 파일 | 되돌리지 말 것 (대표) |
|---|---|---|
| 롱키 · 팝업 · 두 엄지 롤오버 | [key-press](.claude/rules/key-press.md) | 키의 이동·뗌·롱키 콜백에서 (row, column) 을 빼지 말 것. `activeKey` 를 바꾸는 곳은 팝업 주인을 지킬 것 |
| 햅틱 · 클릭 사운드 | [feedback](.claude/rules/feedback.md) | 입력 메서드에 햅틱을 되살리지 말 것(진동 두 번). 오디오 세션은 `.ambient` 만(호스트 앱 음악이 끊김) |
| 테마 · 키 눌림 · 배경 사진 | [theme-background](.claude/rules/theme-background.md) | `ThemeSettings` 디코딩은 모든 키를 `decodeIfPresent`. 배경 사진은 `backgroundImageId` 가 바뀔 때만 다시 읽을 것 |
| 조기 터치 · 키보드 재생성 누수 | [early-touch](.claude/rules/early-touch.md) | 누름 시작은 한 번만. `EarlyTouchRegistry` 를 전역으로 되돌리지 말 것 |
| 호스트 입력창 · 커서 · 자동 대문자 | [host-text](.claude/rules/host-text.md) | `freezeComposerIfCaretMoved()` 를 우회하지 말 것. `autocapitalizationType` 으로 판정하지 말 것 |
| 모드 · 레이아웃 · 기능행 · 기호 페이지 · 모음 키 | [keyboard-layout](.claude/rules/keyboard-layout.md) | 기능행 자식 폭 합 = `effectiveTotalWidth`. 모음 키 동작 기본값 `.gestureMulti` 를 바꾸지 말 것 |
| 한손 모드 · 하단 여백 · 키보드 높이 | [placement-insets](.claude/rules/placement-insets.md) | 높이 계산 지점 셋을 함께 고칠 것. 화면 크기로 34pt 를 추정해 더하지 말 것 |
| 한글 조합 · 천지인 · 백스페이스 | [hangul-composition](.claude/rules/hangul-composition.md) | ㆍ 토글 6쌍은 반드시 쌍으로. 백스페이스 기본값(자소 단위)을 바꾸지 말 것 |
| 긋기 인식 · 모음 판정 | [gesture](.claude/rules/gesture.md) | 순정 실측 스펙이 기준. `ㅠ=↑↓↑↓` 를 되살리지 말 것. 끈 대각선의 트라이 노드를 지우지 말 것 |
| 설정 저장소 · 전체 접근 | [settings-store](.claude/rules/settings-store.md) | `fullAccessStatus` 를 UI 조건으로 쓰지 말 것(앱은 전체 접근 꺼짐을 감지할 수 없다) |
| 단어 추천 | [word-suggestion](.claude/rules/word-suggestion.md) | `UITextChecker` 는 메인 스레드 전용. 글자를 지우기 전 가드 셋을 빼지 말 것 |
| 약어(단축어) | [abbreviation](.claude/rules/abbreviation.md) | 접미 매칭은 내용 구분자를 포함한 트리거만. 트리거에 공백 금지 |
| UI 테스트 · 시뮬레이터에서 키보드 띄우기 | [ui-tests](.claude/rules/ui-tests.md) | 유닛 테스트와 같은 시뮬레이터에서 돌리지 말 것 |

새 규칙은 해당 파일에 더하고, 이 파일에는 모든 작업에 필요한 것만 둔다.

## 신규 입력 추가 시 체크리스트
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
<!-- gstack-gbrain-search-guidance:end -->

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
