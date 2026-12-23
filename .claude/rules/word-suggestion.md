---
paths:
  - "MoaPlusKeyboard/ViewModels/KeyboardViewModel.swift"
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlusKeyboard/Views/AbbreviationCandidateView.swift"
  - "MoaPlusKeyboardTests/*WordSuggestion*"
---

# 단어 추천

## 단어 추천 (메일 제보 2026-11, 설정 `wordSuggestionEnabled` 기본 OFF)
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
