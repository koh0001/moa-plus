---
paths:
  - "MoaPlusKeyboard/Models/KeyboardPlacement.swift"
  - "MoaPlusKeyboard/Utilities/KeyboardMetrics.swift"
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlusKeyboard/Views/KeyboardView.swift"
  - "MoaPlus/Settings/DeviceSafeArea.swift"
  - "MoaPlus/Settings/KeyboardSizeSettingsView.swift"
  - "MoaPlusKeyboardTests/OneHanded*"
  - "MoaPlusKeyboardTests/KeyboardBottomInset*"
  - "MoaPlusKeyboardTests/KeyboardHostActiveReload*"
---

# 한손 모드 · 하단 여백 · 키보드 높이

## 한손 모드 (v2.2.5 / 앱스토어 리뷰)
`KeyboardSettings.keyboardPlacement`(`.full` 기본/`.left`/`.center`/`.right`) + `oneHandedWidthRatio`(0.70~0.90, `.center` 는 0.80~0.96, 기본 0.82).
- `KeyboardView.body` 가 바깥 `GeometryReader` 에서 **전체 폭 기준**으로 아이폰 세로인지 판정하고, 본체
  (`keyboardContent`)를 좁힌 폭으로 그대로 그린 뒤 빈쪽에 띠(반대쪽 이동 / 전체 폭)를 붙인다. 그리드·기능행·
  팝업·오버레이는 주어진 폭을 따르므로 별도 분기가 없다
- `.coordinateSpace(name: "keyboardPreview")` 는 **좁힌 본체 안쪽**에 둘 것 — 긋기 시작점·오버레이·팝업이 이
  좌표계라 바깥에 두면 띠 폭만큼 어긋난다. EarlyTouch 키 찾기는 `.global` 이라 무관
- 배경은 한손 모드일 때 바깥에서 한 번만 그린다(`keyboardContent(drawsBackground:)`). 배경 사진은 띠 폭을
  `keyboardBackground(photoFocusInsets:)` 로 넘겨 본체 기준으로 놓는다(이슈 #39 — [theme-background.md](theme-background.md) "배경 사진 맞춤 · 크기")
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

## 하단 여백 / 홈 인디케이터 회피 (v2.1.2 build 21 / 리뷰 제보: 스페이스바 → 홈 화면 이탈)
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
  UI 조작 없이 띄울 수 없다(UI 테스트로는 가능 — [ui-tests.md](ui-tests.md)). 이 판정은 제보자 기기·iOS 의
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
- `extraBottomInsetRange` 상한 34pt 는 자동이 무동작일 때 **수동만으로** 홈 제스처
  구역을 전부 비울 수 있게 하는 탈출구다. 좁히지 말 것
