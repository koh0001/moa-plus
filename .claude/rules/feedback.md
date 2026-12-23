---
paths:
  - "MoaPlusKeyboard/ViewModels/KeyboardViewModel.swift"
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlusKeyboard/Views/FunctionRowView.swift"
  - "MoaPlusKeyboard/Utilities/HapticManager.swift"
  - "MoaPlusKeyboard/Utilities/ClickSoundPlayer.swift"
  - "MoaPlus/Settings/FeedbackSettingsView.swift"
  - "scripts/make_click_sounds.py"
  - "MoaPlusKeyboardTests/*Haptic*"
  - "MoaPlusKeyboardTests/ClickSound*"
---

# 햅틱 · 클릭 사운드

## 햅틱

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

## 클릭 사운드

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
