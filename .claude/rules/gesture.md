---
paths:
  - "MoaPlusKeyboard/Engine/GestureAnalyzer.swift"
  - "MoaPlusKeyboard/Engine/VowelResolver.swift"
  - "MoaPlusKeyboard/Models/VowelPattern.swift"
  - "MoaPlusKeyboard/Models/SwipeProfile.swift"
  - "MoaPlusKeyboard/Models/GestureDirection.swift"
  - "MoaPlusKeyboard/Models/ColumnGestureOverride.swift"
  - "MoaPlusKeyboard/Utilities/GestureSettings.swift"
  - "MoaPlusKeyboard/Utilities/GestureDebugLog.swift"
  - "MoaPlusKeyboard/Views/GestureOverlayView.swift"
  - "MoaPlus/Settings/Gesture*.swift"
  - "MoaPlusKeyboardTests/*Gesture*"
  - "MoaPlusKeyboardTests/*Vowel*"
  - "MoaPlusKeyboardTests/CurvedFirstStroke*"
  - "MoaPlusKeyboardTests/DeviceMeasured*"
  - "MoaPlusKeyboardTests/Moakey*"
  - "MoaPlusKeyboardTests/*Sector*"
  - "MoaPlusKeyboardTests/ColumnCorrection*"
  - "MoaPlusKeyboardTests/*TypoMark*"
---

# 긋기 인식 · 모음 판정 (순정 모아키 스펙)

## 순정 모아키 입력 스펙 (기준 — 2026-08 영상 실측으로 확정)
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

## 휘어진 한 획 재해석 (v2.2.4 / 메일 제보 "오타→오티")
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

## 긋기 노이즈 처리 (GestureAnalyzer)
- `directionMagnitudes`는 획이 이어지는 동안 **실제 길이로 갱신**된다(`strokeOriginPoint` 기준). 등록 시점 변위만 담으면 모든 비율 판정이 임계값을 "직전 획 길이"로 착각한다
- 후행 노이즈 트림은 **절대 크기(`edgeNoiseCap`) + 직전 획 대비 비율(`trailingNoiseRatio` 0.4)** 를 함께 보고, 꼬리가 여러 조각일 수 있어 반복 제거. 절대 크기만 쓰면 ㅒ/ㅖ/ㅙ/ㅞ의 짧은 마지막 획이 잘려 얘→야, 왜→와 회귀 발생 (`GestureOverDetectionCharacterizationTests` 가드)

## 대각선 모음 매핑 (기본값)
```
↖ ↗ = ㅣ,  ↙ ↘ = ㅡ  (설정에서 변경 가능)
```
모음 제스처 전체 표: [README.md](../../README.md) 참조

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

## 세로 라인별 보정

- **세로 라인별 보정 끄기 (리뷰 2026-09-16)**: `GestureSettings.columnCorrectionEnabled` = false 면 모든 열이
  중립값(회전 0°). 열별 `ColumnGestureOverride.isEnabled = false` 는 "기본 보정으로 복귀" 라 끄는 수단이
  아니다. 분석기는 열 보정을 `GestureSettings` 조회 함수로만 읽으므로 새 조회를 추가할 때도
  `columnOverride(forColumn:)` 를 거칠 것 (`ColumnCorrectionToggleTests`)
