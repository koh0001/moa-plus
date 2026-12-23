---
paths:
  - "MoaPlusUITests/**"
  - ".github/workflows/ci.yml"
---

# UI 테스트 · 시뮬레이터에서 키보드 띄우기

## 시뮬레이터에서 키보드 익스텐션 E2E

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
