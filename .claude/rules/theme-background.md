---
paths:
  - "MoaPlusKeyboard/Models/ThemeSettings.swift"
  - "MoaPlusKeyboard/Utilities/BackgroundImageManager.swift"
  - "MoaPlusKeyboard/Views/KeyboardView.swift"
  - "MoaPlusKeyboard/Views/ConsonantKeyView.swift"
  - "MoaPlusKeyboard/KeyboardViewController.swift"
  - "MoaPlus/Settings/AppearanceSettingsView.swift"
  - "MoaPlusKeyboardTests/ThemeDarkMode*"
  - "MoaPlusKeyboardTests/BackgroundImage*"
  - "MoaPlusKeyboardTests/KeyboardSettingsCache*"
  - "MoaPlusKeyboardTests/KeyAppearance*"
---

# 테마 · 키 눌림 표시 · 배경 사진

- **라이트/다크 (이슈 #30)**: 밝은 버튼 프리셋(기본 그레이·블루 포인트·베이지)은 `presetDark*` 짝을 가진
  **동적 색**(`UIColor { traits in }`)이라 trait 만 바뀌면 스스로 바뀐다 — 색 캐시 재계산 불필요.
  동적 색은 프리셋별 `static` 팔레트로 **한 번만** 만든다(매번 새로 만들면 `Color` 비교가 달라져
  `KeyboardSettingsCacheTests` 가 깨진다). 어두운 프리셋·커스텀은 모드 무관. 설정의 테마 모드는
  `KeyboardViewController.applyAppearanceMode()` 가 **컨트롤러**의 `overrideUserInterfaceStyle` 에
  건다(자식 호스팅 VC 는 trait 를 부모 VC 에서 받으므로 뷰에 걸면 안 닿을 수 있음). v2.2.4 까지 이 설정은
  저장만 되고 키보드에 적용되지 않았다 (`ThemeDarkModeTests`)
- **키 눌림 표시 (리뷰 2026-09-28)**: 눌린 키는 투명도가 아니라 **반대쪽 키 색**(일반 키 → 기능키 색,
  기능키 → 일반 키 색)으로 바뀐다. 투명도만 낮추면 뒤 배경 `systemGray6` 이 키 색과 거의 같아 티가 안 난다.
  짧은 탭은 `KeyView.pressLinger` 로 **누른 때부터** 최소 0.08초 보인다 — 뗀 때부터 재면 연타할 때 표시가 이어져
  탭마다 깜빡이지 않는다. 연타 간격(~100ms)보다 길게 늘리지 말 것
  어두운 키(다크 모드 · 다크 차콜 · 네이비)는 두 색이 비슷해 `keySurface` 의 `PressedKeyStyle` 이 키 색을 밝힌다.
  밝은 화면의 글래스는 예외 — 유리가 어두운 색을 이미 회색으로 밝혀 그려서 밝히면 묻힌다
- **키 뷰 비교**: 그리드는 `KeyView` 를 `.equatable()` 로 건너뛴다. 키 모양에 쓰는 입력을 더하면 `KeyView.==` 에도 넣을 것
  (설정은 `KeyboardSettings.revision` 하나로 본다)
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
- **키 글자 크기 · 굵기**: 키 글자는 `KeyboardSettings.keyFont(size:weight:)` 로만 만든다 — `.system(size:)` 을 직접
  쓰면 그 키만 설정을 안 따른다. 작은 힌트 · 아이콘 · 드래그 미리보기는 일부러 뺐다. 기본값(100% · 기본 굵기)은
  설정이 없던 때와 같은 픽셀이어야 한다 (`KeyAppearanceTests`)
- **키보드 배경 진하기**: 100% 미만이면 컨트롤러 뷰를 `.clear` 로 바꾸고 `KeyboardView` 의 `systemGray6` 한 층만
  비친다 — 둘 다 칠하면 겹쳐서 안 비친다. 뒤에 보이는 것은 iOS 가 흐리게 처리한 앱 화면이다
  0% 에서도 남는 회색은 iOS 의 키보드 바탕이다(글래스를 끄면 자판 가장자리와 iOS 아래 띠의 픽셀이 같다). 글래스를 켜면
  유리 그림자가 더해져 밝은 화면에서 조금 더 어둡다. 앱에서 없앨 수 없다
- **글래스 ↔ 배경 진하기**: 토글과 슬라이더는 `ThemeSettings.setLiquidGlassKeys` · `setKeyboardBackgroundOpacity` 로만
  바꾼다 — 켜면 0%, 끄면 이전 값, 글래스를 켠 채 직접 고른 값은 다시 덮어쓰지 않는다. 0% 로 두어도 메모리는 글래스만
  켤 때와 같다(iOS 26.5 시뮬레이터 42~43MB, 글래스를 끄면 37MB)
- **리퀴드 글래스 키 (iOS 26+)**: 키 바탕은 모두 `keySurface(_:shadow:)` 로 그린다. 그 아래 버전과 아이폰 12 이하
  (`KeyboardSettings.supportsGlassKeys`, 경계는 추정)에서는 설정이 켜져 있어도 기존 모양이고 설정 항목도 안 보인다. 시뮬레이터 측정으로 익스텐션 메모리가 약 5MB 늘었다(iOS 26.5:
  36~38MB → 41~43MB, 다시 열어도 쌓이지 않음) — 기본값을 켜짐으로 바꾸려면 실기기 메모리부터 잴 것
  **느려지는 자리**: 유리는 만드는 값이 크다. `GlassKeySurface` 는 색이 같으면 다시 만들지 않고, 누른 색은 유리 색을
  바꾸지 않고 위에 덮는다. iPhone 16 Pro 에서 초당 10타로 재면 이 둘이 없을 때 끊김 110~128ms/s · CPU 48%, 있으면
  0 · 29~38%, 유리를 끄면 0 · 18~23%. 유리 쪽을 고치면 **실기기**에서 다시 잴 것. `GlassEffectContainer` 로 묶으면 더
  가볍지만 유리가 키 글자 **앞으로** 올라와 글자가 안 보인다 — 쓰지 말 것
