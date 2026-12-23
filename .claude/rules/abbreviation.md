---
paths:
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlusKeyboard/ViewModels/KeyboardViewModel.swift"
  - "MoaPlusKeyboard/Engine/AbbreviationEngine.swift"
  - "MoaPlusKeyboard/Models/ShortcutExpansion.swift"
  - "MoaPlusKeyboard/Views/AbbreviationCandidateView.swift"
  - "MoaPlus/Settings/AbbreviationSettingsView.swift"
  - "MoaPlusKeyboardTests/*Abbreviation*"
  - "MoaPlusKeyboardTests/*TextReplacement*"
---

# 약어(단축어)

## 약어(단축어) 트리거 매칭 규칙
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
