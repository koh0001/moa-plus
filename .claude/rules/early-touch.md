---
paths:
  - "MoaPlusKeyboard/Utilities/EarlyTouch.swift"
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlusKeyboard/Views/KeyboardView.swift"
  - "MoaPlusKeyboard/Views/ConsonantKeyView.swift"
  - "MoaPlusKeyboard/Views/ConsonantGridView.swift"
  - "MoaPlusKeyboard/Views/FunctionRowView.swift"
  - "MoaPlusKeyboardTests/EarlyTouch*"
---

# 조기 터치 · 키보드 재생성 누수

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
