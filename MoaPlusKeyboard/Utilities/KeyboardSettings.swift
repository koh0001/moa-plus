import Foundation
import Combine
import SwiftUI  // 미리 계산한 키 색상(Color) 캐시용

/// Central settings store shared between keyboard extension and container app via App Group
final class KeyboardSettings: ObservableObject {
    static let shared = KeyboardSettings()

    /// App Group identifier for shared defaults
    static let appGroupId = "group.com.moaki.keyboard"

    /// UserDefaults keys
    private enum Keys {
        static let gestureSettings = "gestureSettings"
        static let themeSettings = "themeSettings"
        static let secondaryKeyActions = "secondaryKeyActions"
        static let longPressPrimaryMigrated = "longPressPrimaryMigrated"
        static let shortcutExpansions = "shortcutExpansions"
        static let showGesturePreview = "showGesturePreview"
        static let showSecondaryHints = "showSecondaryHints"
        static let hintSize = "hintSize"
        static let sideKeyWidthRatio = "sideKeyWidthRatio"
        static let keyboardHeightScale = "keyboardHeightScale"
        static let keyboardAutoBottomInset = "keyboardAutoBottomInset"
        static let keyboardExtraBottomInset = "keyboardExtraBottomInset"
        static let keyboardGeometryDiagnostic = "keyboardGeometryDiagnostic"
        static let earlyTouchDiagnostic = "earlyTouchDiagnostic"
        static let earlyTouchDelayedDiagnostic = "earlyTouchDelayedDiagnostic"
        static let autoCapitalizeDiagnostic = "autoCapitalizeDiagnostic"
        static let bracketReturnDiagnostic = "bracketReturnDiagnostic"
        static let textReplacementDiagnostic = "textReplacementDiagnostic"
        static let wordSuggestionEnabled = "wordSuggestionEnabled"
        static let fullAccessDiagnostic = "fullAccessDiagnostic"
        static let keyboardMeasuredBottomInset = "keyboardMeasuredBottomInset"
        static let showGlobeKey = "showGlobeKey"
        static let showDismissKeyboardKey = "showDismissKeyboardKey"
        static let compactReturnKeyEnabled = "compactReturnKeyEnabled"
        static let keyboardPlacement = "keyboardPlacement"
        static let oneHandedWidthRatio = "oneHandedWidthRatio"
        static let consonantDiagonalDerivation = "consonantDiagonalDerivation"
        static let longPressDelay = "longPressDelay"
        static let clickSoundEnabled = "clickSoundEnabled"
        static let customClickSoundEnabled = "customClickSoundEnabled"
        static let clickSoundVolume = "clickSoundVolume"
        static let customClickSound = "customClickSound"
        static let customClickSoundHeadphonesUseMediaVolume = "customClickSoundHeadphonesUseMediaVolume"
        static let showDetailedHints = "showDetailedHints"
        static let autoBracketEnabled = "autoBracketEnabled"
        static let returnToLettersAfterBracket = "returnToLettersAfterBracket"
        static let englishAutoCapitalize = "englishAutoCapitalize"
        static let englishLongPressUppercase = "englishLongPressUppercase"
        static let wordDeleteEnabled = "wordDeleteEnabled"
        static let backspaceDeletesWholeSyllable = "backspaceDeletesWholeSyllable"
        static let gestureDebugLogEnabled = "gestureDebugLogEnabled"
        static let backspaceSpeed = "backspaceSpeed"
        static let wordDeleteDelay = "wordDeleteDelay"
        static let cursorMoveBySpaceDragEnabled = "cursorMoveBySpaceDragEnabled"
        static let cursorRepeatSpeed = "cursorRepeatSpeed"
        static let periodOnDoubleSpace = "periodOnDoubleSpace"
        static let doubleFinalTypoFix = "doubleFinalTypoFix"
        static let abbreviationEnabled = "abbreviationEnabled"
        static let systemTextReplacementEnabled = "systemTextReplacementEnabled"
        static let abbreviationUndoOnBackspace = "abbreviationUndoOnBackspace"
        static let abbreviationKeepConfirmSpace = "abbreviationKeepConfirmSpace"
        static let abbreviationTriggerPolicy = "abbreviationTriggerPolicy"
        static let layoutCustomization = "layoutCustomization"
        static let firstLaunchModalShown = "firstLaunchModalShown"
        static let rememberLastKeyboardMode = "rememberLastKeyboardMode"
        static let lastKeyboardLetterMode = "lastKeyboardLetterMode"
        static let lastSeenWhatsNewVersion = "lastSeenWhatsNewVersion"
    }

    /// Shared UserDefaults (App Group) with fallback to standard
    private let defaults: UserDefaults

    /// Guards against redundant saves while loadAll() is assigning values
    private var isLoading = false

    // MARK: - Gesture Settings

    @Published var gestureSettings: GestureSettings = .default {
        didSet { guard !isLoading else { return }; save(gestureSettings, forKey: Keys.gestureSettings) }
    }

    // MARK: - Theme Settings

    @Published var themeSettings: ThemeSettings = .default {
        didSet {
            // 색 캐시는 `isLoading` 가드 앞에서 갱신한다 — 가드는 디스크 재저장만
            // 막는다. 뒤에 두면 "설정에서 색을 바꿨는데 키보드가 안 변함"이 된다.
            rebuildResolvedColors()
            guard !isLoading else { return }
            save(themeSettings, forKey: Keys.themeSettings)
        }
    }

    /// 미리 계산해 둔 키 색상.
    ///
    /// `ThemeSettings` 는 값 타입이고 `backgroundImageId: String?` 를 포함해 복사마다
    /// retain/release 가 발생한다. `resolved*` 는 computed 라 호출마다 Color 를 새로
    /// 만든다. 뷰들이 키마다 `KeyboardSettings.shared.themeSettings` 를 읽고 있어서
    /// 그리드 렌더 1회에 구조체 복사 약 56회 + Color 할당 약 56회가 나갔다.
    /// 테마가 바뀔 때만 다시 계산한다.
    ///
    /// .claude/rules/feedback.md 가 "매번 직접 읽음"을 제약으로 명시한 것은 `HapticManager` 다
    /// (키 입력당 1회라 비용이 무시 가능하고, 설정 즉시 반영이 목적) — 렌더 경로에는
    /// 해당하지 않으므로 `HapticManager` 는 건드리지 않았다.
    private(set) var resolvedKeyBackground: Color = ThemeSettings.default.resolvedKeyBackground
    private(set) var resolvedKeyText: Color = ThemeSettings.default.resolvedKeyText
    private(set) var resolvedFunctionKeyBackground: Color = ThemeSettings.default.resolvedFunctionKeyBackground

    /// 키 글자 · 키 모양도 같은 이유로 미리 풀어 둔다.
    private var keyFontScale: CGFloat = 1
    private var keyFontWeight: Font.Weight?
    private(set) var usesGlassKeys = false

    /// 리퀴드 글래스 키를 쓸 수 있는 기기인지. 아니면 설정도 숨기고, 켜 둔 값이 있어도 일반 키로 그린다.
    static let supportsGlassKeys: Bool = {
        guard #available(iOS 26.0, *) else { return false }
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return !isTooSlowForGlass(machine: machine)
    }()

    /// 아이폰 12(A14, `iPhone13,x`) 이하. 유리는 iPhone 16 Pro 에서도 프레임마다 GPU 를 ~7ms 쓴다(끄면 ~2ms).
    /// shortcut: 경계는 실측이 아니라 추정이고 아이패드는 막지 않는다, 느리다는 제보가 오면 올릴 것
    static func isTooSlowForGlass(machine: String) -> Bool {
        guard machine.hasPrefix("iPhone"), let major = Int(machine.dropFirst(6).prefix { $0 != "," }) else { return false }
        return major < 14
    }

    /// 키에 적히는 **글자**의 폰트. `size` · `weight` 는 그 자리의 원래 값 — 기본 설정이면 그대로 나온다.
    /// 아이콘 · 롱프레스 힌트(크기 설정이 따로 있음) · 드래그 미리보기에는 쓰지 않는다.
    func keyFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size * keyFontScale, weight: keyFontWeight ?? weight)
    }

    private func rebuildResolvedColors() {
        keyFontScale = CGFloat(themeSettings.clampedKeyFontScale)
        keyFontWeight = themeSettings.keyFontWeight.fontWeight
        usesGlassKeys = Self.supportsGlassKeys && themeSettings.liquidGlassKeysEnabled
        resolvedKeyBackground = themeSettings.resolvedKeyBackground
        resolvedKeyText = themeSettings.resolvedKeyText
        resolvedFunctionKeyBackground = themeSettings.resolvedFunctionKeyBackground
    }

    // MARK: - Secondary Key Actions (Long-press mappings)

    @Published var secondaryKeyActions: [SecondaryKeyAction] = SecondaryKeyAction.defaults {
        didSet {
            // 인덱스 재빌드는 `isLoading` 가드보다 **앞**에 둔다. 가드는 디스크
            // 재저장만 막는 것이고, `loadAll()` 로 값이 바뀐 뒤에도 인덱스는 새 값을
            // 가리켜야 한다. 뒤에 두면 "설정에서 롱프레스 매핑을 고쳤는데 키보드는
            // 예전 걸 낸다"는 stale 버그가 된다.
            rebuildSecondaryActionIndex()
            guard !isLoading else { return }
            save(secondaryKeyActions, forKey: Keys.secondaryKeyActions)
        }
    }

    /// `secondaryKeyActions` 의 keyId → 액션 인덱스.
    ///
    /// 원래 조회가 29개 배열 선형 String 탐색이었다. 당시 `KeyGridView` 가 키마다 최대
    /// 2회(영문 숫자 경로 + 일반 경로) 불러 그리드 렌더 1회에 최대 812회 String 비교가
    /// 나갔다. 조회 자체는 O(1) 로 바꾸고 공개 API 시그니처는 그대로 뒀다. 지금 그리드는
    /// 키마다 1회만 조회한다(`KeyGridView.longPressBinding`).
    private var secondaryActionIndex: [String: SecondaryKeyAction] = Dictionary(
        SecondaryKeyAction.defaults.map { ($0.keyId, $0) }, uniquingKeysWith: { first, _ in first })

    private func rebuildSecondaryActionIndex() {
        // 같은 keyId 가 중복되면 앞선 항목을 남긴다 — `first(where:)` 의 기존 동작과 같다.
        secondaryActionIndex = Dictionary(
            secondaryKeyActions.map { ($0.keyId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// 이슈 #37 일회성 이전(`migrateLongPressPrimaryIfNeeded`)을 마쳤는지. 설정이 아니라
    /// 이전 기록이다 — 한 번 켜지면 다시 돌지 않아, 이후 사용자가 팝업 후보 순서를 바꿔도
    /// 롱프레스 출력이 따라 바뀌지 않는다(이제 출력이 떼면 들어가는 글자다).
    @Published var longPressPrimaryMigrated: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(longPressPrimaryMigrated, forKey: Keys.longPressPrimaryMigrated) }
    }

    /// 이슈 #37 이전: 수정 전에는 롱키를 그대로 떼면 (괄호 자동 닫기가 켜져 있으면 닫는 괄호를
    /// 거른) 첫 후보가 들어가고 롱프레스 출력은 무시됐다. 팝업 후보 순서를 바꿔 결과를 고른 기존
    /// 사용자가 업데이트 후에도 같은 글자를 받도록 그 글자를 롱프레스 출력으로 옮기고, 출력만
    /// 고치고 힌트는 기본값 그대로인 사용자(제보자 상태)는 힌트를 새 출력으로 맞춘다
    /// (`SecondaryKeyAction.migratingForPrimaryOutput`).
    ///
    /// 괄호 자동 닫기는 프로퍼티가 아니라 **저장소에서** 읽는다 — `loadAll()` 이 이 함수를
    /// `autoBracketEnabled` 대입보다 먼저 부르므로, 첫 `init` 에서 프로퍼티는 아직 메모리 기본값
    /// (true)이다. 끈 사용자를 켠 것으로 보면 닫는 괄호를 맨 앞에 둔 매핑(ㄱ `) 9 (`)의 결과가
    /// 바뀐다. 키가 없으면(한 번도 바꾸지 않음) 기본값 true. 저장된 매핑은 한글·영문 문자 모드의
    /// 롱키만 쓰므로 거를지 여부 = 이 설정이다.
    ///
    /// `loadAll()` 안(`isLoading` = true)에서 불리므로 `didSet` 은 인덱스만 재빌드하고 디스크에
    /// 쓰지 않는다 — 바뀐 경우에만 여기서 **한 번** 직접 저장하고 기록을 남긴다. 크로스프로세스
    /// 알림도 로딩 중이라 나가지 않는데, 앱과 익스텐션이 같은 공유 저장소를 보고 각자 같은 결과를
    /// 내므로(결과에 다시 적용해도 무변화) 알릴 필요가 없다.
    private func migrateLongPressPrimaryIfNeeded() {
        guard !longPressPrimaryMigrated else { return }
        let autoBracketOnDisk = defaults.object(forKey: Keys.autoBracketEnabled) as? Bool ?? true
        let migrated = SecondaryKeyAction.migratingForPrimaryOutput(
            secondaryKeyActions, filteringClosingBrackets: autoBracketOnDisk)
        if migrated != secondaryKeyActions {
            secondaryKeyActions = migrated
            save(migrated, forKey: Keys.secondaryKeyActions)
        }
        longPressPrimaryMigrated = true
        defaults.set(true, forKey: Keys.longPressPrimaryMigrated)
    }

    // MARK: - Shortcut Expansions

    @Published var shortcutExpansionStore: ShortcutExpansionStore = ShortcutExpansionStore() {
        didSet { guard !isLoading else { return }; save(shortcutExpansionStore, forKey: Keys.shortcutExpansions) }
    }

    /// Master switch for abbreviation expansion. When `false`, registered
    /// shortcut expansions remain on disk but are not triggered, so the
    /// user can opt out without losing their data.
    @Published var abbreviationEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(abbreviationEnabled, forKey: Keys.abbreviationEnabled) }
    }

    /// iOS 텍스트 대치(설정 › 일반 › 키보드 › 텍스트 대치)도 단축어로 펼친다 (앱스토어 리뷰 2026-10). 기본 OFF.
    /// 목록은 키보드만 받을 수 있다(`requestSupplementaryLexicon`) — 앱 화면에는 없다.
    @Published var systemTextReplacementEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(systemTextReplacementEnabled, forKey: Keys.systemTextReplacementEnabled) }
    }

    /// 확장 직후 백스페이스 한 번으로 원래 트리거를 되살릴지 (iOS 텍스트 대치와 동일한 undo).
    /// 사용자 제보상 "띄어쓰기를 지우면 단축어가 사라진다" 로 인지되는 동작이라 끌 수 있게 뒀다.
    @Published var abbreviationUndoOnBackspaceEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(abbreviationUndoOnBackspaceEnabled, forKey: Keys.abbreviationUndoOnBackspace) }
    }

    /// 확장을 확정한 **스페이스**를 결과 뒤에 남길지.
    ///
    /// 기호(`.` `,` `!` …)와 엔터는 이 설정과 무관하게 항상 남긴다 — 기호는 사용자가 의도한
    /// 문장부호이고 엔터는 줄바꿈/전송이라, 빼면 입력을 삼키는 것이 된다. 순수한 확정
    /// 신호인 스페이스만 대상이다.
    @Published var abbreviationKeepConfirmSpaceEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(abbreviationKeepConfirmSpaceEnabled, forKey: Keys.abbreviationKeepConfirmSpace) }
    }

    /// 신규 단축어 등록 시 허용할 트리거 강도. **메인 앱 등록 검증 전용**이며 익스텐션
    /// 런타임 매칭에는 관여하지 않는다 — 이미 저장된 짧은 트리거는 계속 동작해야 하므로
    /// 엔진에 길이 필터를 넣으면 기존 사용자가 깨진다.
    @Published var abbreviationTriggerPolicy: AbbreviationTriggerPolicy = .safe {
        didSet { guard !isLoading else { return }; writePrimitive(abbreviationTriggerPolicy.rawValue, forKey: Keys.abbreviationTriggerPolicy) }
    }

    // MARK: - Display Settings

    @Published var showGesturePreview: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(showGesturePreview, forKey: Keys.showGesturePreview) }
    }

    @Published var showSecondaryHints: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(showSecondaryHints, forKey: Keys.showSecondaryHints) }
    }

    /// Hint size: 0 = small, 1 = normal, 2 = large
    @Published var hintSize: Int = 1 {
        didSet { guard !isLoading else { return }; writePrimitive(hintSize, forKey: Keys.hintSize) }
    }

    /// Auto-close brackets: (), {}, []
    @Published var autoBracketEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(autoBracketEnabled, forKey: Keys.autoBracketEnabled) }
    }

    /// 기호 자판에서 괄호를 탭하면 원래 한글/영문 자판으로 (앱스토어 리뷰 2026-11). 기본 OFF.
    @Published var returnToLettersAfterBracket: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(returnToLettersAfterBracket, forKey: Keys.returnToLettersAfterBracket) }
    }

    /// Show all popup candidates on key (detailed hint mode)
    @Published var showDetailedHints: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(showDetailedHints, forKey: Keys.showDetailedHints) }
    }

    /// Click sound - stored independently (not inside ThemeSettings) for reliable decoding
    @Published var clickSoundEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(clickSoundEnabled, forKey: Keys.clickSoundEnabled) }
    }

    /// 클릭 소리 종류. false = 기본음(시스템 사운드 1104, 음량 조절 없음), true = 커스텀음 + 음량.
    /// 기본값을 바꾸지 말 것 — 업데이트만으로 기존 사용자의 클릭 소리가 바뀐다.
    /// 커스텀음은 전체 접근이 켜진 키보드에서만 난다(`KeyboardViewController.playClickSoundIfEnabled`).
    @Published var customClickSoundEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(customClickSoundEnabled, forKey: Keys.customClickSoundEnabled) }
    }

    /// 커스텀음 종류(청축·적축 …). 저장은 raw value — 모르는 값이면 기본 소리.
    @Published var customClickSound: CustomClickSound = .defaultSound {
        didSet { guard !isLoading else { return }; writePrimitive(customClickSound.rawValue, forKey: Keys.customClickSound) }
    }

    /// 커스텀음 음량. 범위는 `KeyboardMetrics.clickSoundVolumeRange`, 기본음에는 적용되지 않는다.
    @Published var clickSoundVolume: Double = KeyboardMetrics.defaultClickSoundVolume {
        didSet { guard !isLoading else { return }; writePrimitive(clickSoundVolume, forKey: Keys.clickSoundVolume) }
    }

    /// 이어폰·블루투스에서도 커스텀음을 미디어 음량 방식으로(기본 OFF). 켜면 크게 나지만 무음 모드에서도 이어폰으로 난다
    /// — 끄면 시스템 사운드라 무음 모드를 지키지만 작다(`ClickSoundPlayer`).
    @Published var customClickSoundHeadphonesUseMediaVolume: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(customClickSoundHeadphonesUseMediaVolume, forKey: Keys.customClickSoundHeadphonesUseMediaVolume) }
    }

    // MARK: - Layout Settings

    /// Side key width ratio (0.2 ~ 1.0, default 0.7 for square keys)
    @Published var sideKeyWidthRatio: Double = 0.7 {
        didSet { guard !isLoading else { return }; writePrimitive(sideKeyWidthRatio, forKey: Keys.sideKeyWidthRatio) }
    }

    /// Keyboard container height multiplier applied on top of the per-idiom
    /// base height (iPhone 260pt / iPad screen-derived). Clamped to
    /// `KeyboardMetrics.keyboardHeightScaleRange` at the metrics layer so a
    /// corrupt stored value can never collapse the grid.
    /// Requested repeatedly in App Store reviews (v1.8.0, 4 separate users).
    @Published var keyboardHeightScale: Double = KeyboardMetrics.defaultKeyboardHeightScale {
        didSet { guard !isLoading else { return }; writePrimitive(keyboardHeightScale, forKey: Keys.keyboardHeightScale) }
    }

    /// 홈 인디케이터(물리 홈 버튼 없는 기기) 영역을 자동으로 비운다.
    ///
    /// 기본 **ON**. 스페이스바가 화면 맨 아래 홈 제스처 구역에 붙어 있어
    /// 스페이스를 누르다 홈 화면으로 튕긴다는 제보가 이 설정의 출발점이다.
    /// 켜면 기기 하단 안전영역만큼 키보드 콘텐츠를 올리고 컨테이너 높이도 같이
    /// 키워 키 크기는 유지한다. 홈 버튼 기기에서는 안전영역이 0이라 무동작.
    @Published var keyboardAutoBottomInsetEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(keyboardAutoBottomInsetEnabled, forKey: Keys.keyboardAutoBottomInset) }
    }

    /// 자동 여백 **위에** 더 얹는 추가 하단 여백(pt).
    /// `KeyboardMetrics.extraBottomInsetRange` 로 클램프되므로 저장값이 손상돼도
    /// 레이아웃이 깨지지 않는다. 자동을 꺼도 이 값은 그대로 적용된다 —
    /// 즉 자동 OFF + 추가 여백만으로 완전 수동 지정이 된다.
    @Published var keyboardExtraBottomInset: Double = KeyboardMetrics.defaultExtraBottomInset {
        didSet { guard !isLoading else { return }; writePrimitive(keyboardExtraBottomInset, forKey: Keys.keyboardExtraBottomInset) }
    }

    /// **v2.2.6 부터 렌더에 쓰지 않는다.** 지구본 표시는 `KeyboardViewModel.canSwitchInputMode`
    /// (= iOS `needsInputModeSwitchKey`)만으로 정한다 — 기본 OFF 였던 탓에 지구본이 필요한
    /// 아이패드·홈 버튼 아이폰 사용자가 키보드를 바꿀 수단이 없었다. 저장 키는 기존
    /// 설치와의 호환을 위해 남겨 둔다.
    @Published var showGlobeKey: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(showGlobeKey, forKey: Keys.showGlobeKey) }
    }

    /// 키보드 내림 키 (이슈 #51). 기본값은 기기마다 다르다 — 아이패드 순정 키보드처럼 아이패드는 켜짐,
    /// 아이폰은 꺼짐(기능행이 좁다). 전체 접근이 꺼진 사용자는 App Group 을 못 읽어 이 기본값을 쓴다.
    @Published var showDismissKeyboardKey: Bool = KeyboardSettings.defaultShowDismissKeyboardKey {
        didSet { guard !isLoading else { return }; writePrimitive(showDismissKeyboardKey, forKey: Keys.showDismissKeyboardKey) }
    }

    /// ⏎ 를 키 한 칸 폭으로 (앱스토어 리뷰 "엔터키가 너무 커요"). 남는 폭은 스페이스바가 가져간다. 기본 OFF.
    @Published var compactReturnKeyEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(compactReturnKeyEnabled, forKey: Keys.compactReturnKeyEnabled) }
    }

    static var defaultShowDismissKeyboardKey: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// 한손 모드 위치 (기본 `.full` = 꺼짐). 키보드의 띠 버튼으로도 바뀐다 — 전체 접근이
    /// 꺼져 있으면 App Group 에 못 써서 다음에 키보드를 띄울 때(`loadAll`) 원래 값으로 돌아온다.
    @Published var keyboardPlacement: KeyboardPlacement = .full {
        didSet { guard !isLoading else { return }; writePrimitive(keyboardPlacement.rawValue, forKey: Keys.keyboardPlacement) }
    }

    /// 한손 모드에서 키보드가 차지하는 폭 비율 (`KeyboardPlacement.widthRatioRange`).
    @Published var oneHandedWidthRatio: Double = KeyboardPlacement.defaultWidthRatio {
        didSet { guard !isLoading else { return }; writePrimitive(oneHandedWidthRatio, forKey: Keys.oneHandedWidthRatio) }
    }

    /// 자음 키에서 **대각선으로 진입**한 뒤 이어 그어 천지인 규칙으로 복합모음을
    /// 파생시키는 확장 경로(v1.7 도입). 기본 OFF = **순정 모아키 방식**.
    ///
    /// 순정 모아키(로즈키 드래그 방식)에서 대각선은 최종 결과(↖↗=ㅣ, ↙↘=ㅡ)이지
    /// 뒤에 획을 붙여 발전시키는 진입 획이 아니다. 복합모음은 카디널 조합
    /// (ㅘ=↑→, ㅝ=↓← 등)으로만 만든다 — 이 규칙은 `VowelPattern.patternTrie`
    /// (공통 + 직각 패턴)가 이미 순정과 동일하게 구현하고 있다.
    ///
    /// 이 경로를 켜면 ↙ 뒤에 붙은 작은 꼬리 획이 ㅡ 를 ㅗ/ㅢ/ㅘ 로 승격시켜
    /// "'으'가 '워'로, '이'가 '와'로" 오타가 발생한다(앱스토어 리뷰 3건, 재현 완료 —
    /// `GestureOverDetectionCharacterizationTests`). 그래서 기본값은 OFF 다.
    @Published var consonantDiagonalDerivationEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(consonantDiagonalDerivationEnabled, forKey: Keys.consonantDiagonalDerivation) }
    }

    /// Long-press delay in seconds (0.2 ~ 1.0, default 0.5)
    @Published var longPressDelay: Double = 0.5 {
        didSet { guard !isLoading else { return }; writePrimitive(longPressDelay, forKey: Keys.longPressDelay) }
    }

    // MARK: - Backspace Settings

    /// Word-level delete on long backspace press
    @Published var wordDeleteEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(wordDeleteEnabled, forKey: Keys.wordDeleteEnabled) }
    }

    /// 조합 중인 받침 없는 글자를 백스페이스 한 번에 통째로 지울지(글자 단위, v2.0 이전
    /// 동작). 기본 OFF = 자소 단위(순정 실측 G5: 가→ㄱ). 앱스토어 리뷰 "예전처럼
    /// 자음까지 같이 지워 달라" 제보로 opt-in 추가. 받침은 두 모드 모두 먼저 떨어진다.
    @Published var backspaceDeletesWholeSyllable: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(backspaceDeletesWholeSyllable, forKey: Keys.backspaceDeletesWholeSyllable) }
    }

    /// 실측용 제스처 상세 로그 (입력 기록 보드 → 개발자 리포트 동봉).
    /// 기본 ON — 기록은 기기 로컬(App Group, 최근 200건 순환)에만 남고,
    /// 전송은 사용자가 리포트 보내기를 눌러야만 일어난다. GestureDebugLog 참고.
    @Published var gestureDebugLogEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(gestureDebugLogEnabled, forKey: Keys.gestureDebugLogEnabled) }
    }

    /// Backspace repeat speed: 0=slow(0.12s), 1=normal(0.08s), 2=fast(0.05s)
    @Published var backspaceSpeed: Int = 1 {
        didSet { guard !isLoading else { return }; writePrimitive(backspaceSpeed, forKey: Keys.backspaceSpeed) }
    }

    /// Seconds before switching to word delete (0.8~3.0)
    @Published var wordDeleteDelay: Double = 1.5 {
        didSet { guard !isLoading else { return }; writePrimitive(wordDeleteDelay, forKey: Keys.wordDeleteDelay) }
    }

    /// Space-bar drag moves the cursor (default ON)
    @Published var cursorMoveBySpaceDragEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(cursorMoveBySpaceDragEnabled, forKey: Keys.cursorMoveBySpaceDragEnabled) }
    }

    /// Space-drag hold-to-repeat cursor speed: 0=slow, 1=normal, 2=fast.
    @Published var cursorRepeatSpeed: Int = 1 {
        didSet { guard !isLoading else { return }; writePrimitive(cursorRepeatSpeed, forKey: Keys.cursorRepeatSpeed) }
    }

    /// Double-space inserts a period (iOS-style ". " shortcut, default ON)
    @Published var doubleFinalTypoFixEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(doubleFinalTypoFixEnabled, forKey: Keys.doubleFinalTypoFix) }
    }

    @Published var periodOnDoubleSpaceEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(periodOnDoubleSpaceEnabled, forKey: Keys.periodOnDoubleSpace) }
    }

    /// 단어 추천 바 (기본 OFF — 켜면 키보드가 후보 줄만큼 높아져 기존 사용자 화면이 바뀐다).
    @Published var wordSuggestionEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(wordSuggestionEnabled, forKey: Keys.wordSuggestionEnabled) }
    }

    /// Capitalize the first letter of a sentence in English mode (default OFF).
    /// iOS never forwards its own auto-capitalization to custom keyboards, so
    /// we arm `shiftState = .on` ourselves at sentence starts.
    @Published var englishAutoCapitalizeEnabled: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(englishAutoCapitalizeEnabled, forKey: Keys.englishAutoCapitalize) }
    }

    /// Long-pressing an English letter key inputs its uppercase form (default ON).
    @Published var englishLongPressUppercaseEnabled: Bool = true {
        didSet { guard !isLoading else { return }; writePrimitive(englishLongPressUppercaseEnabled, forKey: Keys.englishLongPressUppercase) }
    }

    // MARK: - Layout Customization (v1.4)

    @Published var layoutCustomization: LayoutCustomization = LayoutCustomization() {
        didSet { guard !isLoading else { return }; save(layoutCustomization, forKey: Keys.layoutCustomization) }
    }

    @Published var firstLaunchModalShown: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(firstLaunchModalShown, forKey: Keys.firstLaunchModalShown) }
    }

    // MARK: - Mode Persistence

    /// When true, the keyboard restores the last-used letter mode (Korean/English)
    /// on launch instead of always starting in Korean.
    @Published var rememberLastKeyboardMode: Bool = false {
        didSet { guard !isLoading else { return }; writePrimitive(rememberLastKeyboardMode, forKey: Keys.rememberLastKeyboardMode) }
    }

    /// Persisted last-used letter mode. Only restored on launch if `rememberLastKeyboardMode == true`.
    /// Stored as a raw string ("korean" / "english") to keep KeyboardSettings independent of KeyboardMode types.
    @Published var lastKeyboardLetterMode: String = "korean" {
        didSet { guard !isLoading else { return }; writePrimitive(lastKeyboardLetterMode, forKey: Keys.lastKeyboardLetterMode) }
    }

    /// 마지막으로 "새로운 기능" 모달을 보여준 앱 버전(CFBundleShortVersionString).
    /// 현재 버전과 다르면 업데이트한 기존 사용자에게 모달을 1회 표시한다.
    /// 신규 사용자는 FirstLaunch 모달만 보고 이 값을 현재 버전으로 미리 set 해
    /// What's New 모달을 건너뛴다(이미 모든 기능이 처음이므로).
    @Published var lastSeenWhatsNewVersion: String = "" {
        didSet { guard !isLoading else { return }; writePrimitive(lastSeenWhatsNewVersion, forKey: Keys.lastSeenWhatsNewVersion) }
    }

    /// Computed repeat interval from speed setting
    var backspaceRepeatInterval: TimeInterval {
        switch backspaceSpeed {
        case 0:  return 0.12
        case 2:  return 0.05
        default: return 0.08
        }
    }

    /// Space-drag hold-to-repeat ramp (start interval → floor) from
    /// `cursorRepeatSpeed`. The repeater accelerates from `initial` toward `min`.
    var cursorRepeatInterval: (initial: TimeInterval, min: TimeInterval) {
        switch cursorRepeatSpeed {
        case 0:  return (0.22, 0.10)    // 느림
        case 2:  return (0.09, 0.028)   // 빠름
        default: return (0.14, 0.045)   // 보통
        }
    }

    // MARK: - App Group health

    /// `true` when the shared App Group UserDefaults loaded successfully.
    /// `false` means provisioning is broken and the host app & keyboard
    /// extension are reading/writing **separate** containers — every
    /// setting change in the host app is invisible to the keyboard.
    /// The host app surfaces this to the user via
    /// `KeyboardSettings.warnIfAppGroupBroken(presenting:)`.
    private(set) var isUsingAppGroup: Bool = true

    // MARK: - Cross-process change notification (darwin)

    /// Darwin notification name posted whenever any persisted setting
    /// changes. Both host app and keyboard extension subscribe to it so
    /// edits in one process are picked up immediately by the other —
    /// without waiting for the keyboard's `viewWillAppear` to fire.
    private static let changeNotificationName =
        "kr.koh0001.moa-plus.KeyboardSettings.changed" as CFString

    private var lastReloadAt: TimeInterval = 0
    private var lastSelfPostAt: TimeInterval = 0
    private var observerToken: UnsafeMutableRawPointer?

    /// 설정이 하나라도 바뀌면 늘어난다. 키 뷰는 설정을 `shared` 에서 바로 읽으므로, 다시 그릴지 판단할 때 이 값을 본다.
    private(set) var revision = 0
    private var revisionCancellable: AnyCancellable?

    // MARK: - Initialization

    private init() {
        // Prefer the shared App Group container. If it can't be created,
        // we use `.standard` so the keyboard at least has settings to
        // read — but the host app and extension will diverge until the
        // user surfaces the issue and reinstalls.
        if let groupDefaults = UserDefaults(suiteName: KeyboardSettings.appGroupId) {
            self.defaults = groupDefaults
            self.isUsingAppGroup = true
        } else {
            self.defaults = .standard
            self.isUsingAppGroup = false
            NSLog("⚠️ MoaPlus KeyboardSettings: App Group '%@' unavailable — settings will not sync between host app and keyboard. Reinstall required.", KeyboardSettings.appGroupId)
        }
        loadAll()
        registerCrossProcessObserver()
        revisionCancellable = objectWillChange.sink { [unowned self] in revision &+= 1 }
    }

    deinit {
        if let observerToken {
            CFNotificationCenterRemoveObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                observerToken,
                CFNotificationName(KeyboardSettings.changeNotificationName),
                nil
            )
        }
    }

    private func registerCrossProcessObserver() {
        let token = Unmanaged.passUnretained(self).toOpaque()
        observerToken = token
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            token,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let settings = Unmanaged<KeyboardSettings>.fromOpaque(observer).takeUnretainedValue()
                settings.handleCrossProcessChange()
            },
            KeyboardSettings.changeNotificationName,
            nil,
            .deliverImmediately
        )
    }

    private func handleCrossProcessChange() {
        let now = Date().timeIntervalSinceReferenceDate
        // Darwin notifications are delivered to *all* observers including
        // the poster. Drop the echo of our own recent post — we already
        // hold the latest values, so reloading just rebuilds SwiftUI for
        // nothing and is what caused the in-process memory leak.
        guard now - lastSelfPostAt > 0.05 else { return }
        // Coalesce bursts from the other process (settings screens often
        // fire several saves within a frame). Re-loading more than ~10x
        // per second is wasted work and floods @Published subscribers.
        guard now - lastReloadAt >= 0.1 else { return }
        lastReloadAt = now
        DispatchQueue.main.async { [weak self] in
            self?.loadAll()
        }
    }

    /// Broadcast a change notification so the *other* process re-reads
    /// settings. Called from every `didSet` writer (via the central
    /// `save`/`writePrimitive` paths).
    private func postCrossProcessChange() {
        guard !isLoading else { return }
        lastSelfPostAt = Date().timeIntervalSinceReferenceDate
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(KeyboardSettings.changeNotificationName),
            nil,
            nil,
            true
        )
    }

    // MARK: - Persistence

    /// 값이 **실제로 달라졌을 때만** 대입한다.
    ///
    /// `@Published` 는 같은 값을 다시 넣어도 `objectWillChange` 를 발행한다.
    /// `loadAll()` 은 크로스프로세스 변경 알림마다 도는데, 무조건 재대입하면
    /// 무관한 설정 하나가 바뀌어도 키보드 트리 전체가 재구성된다. 이 때문에
    /// 지금까지 구독자마다 `removeDuplicates()` 를 개별로 붙여야 했다
    /// (`KeyboardViewController.observeHeightScale` 주석 참조).
    ///
    /// 대입이 일어나지 않으면 `didSet` 도 안 돌아 색·인덱스 캐시 재빌드가
    /// 생략되는데, 값이 같으니 재계산할 것도 없다.
    private func assign<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<KeyboardSettings, T>, _ newValue: T) {
        guard self[keyPath: keyPath] != newValue else { return }
        self[keyPath: keyPath] = newValue
    }

    func loadAll() {
        isLoading = true
        defer { isLoading = false }
        assign(\.gestureSettings, load(GestureSettings.self, forKey: Keys.gestureSettings) ?? .default)
        assign(\.themeSettings, load(ThemeSettings.self, forKey: Keys.themeSettings) ?? .default)
        assign(\.secondaryKeyActions, load([SecondaryKeyAction].self, forKey: Keys.secondaryKeyActions) ?? SecondaryKeyAction.defaults)
        assign(\.longPressPrimaryMigrated, defaults.bool(forKey: Keys.longPressPrimaryMigrated))
        migrateLongPressPrimaryIfNeeded()
        assign(\.shortcutExpansionStore, load(ShortcutExpansionStore.self, forKey: Keys.shortcutExpansions) ?? ShortcutExpansionStore())
        assign(\.abbreviationEnabled, defaults.object(forKey: Keys.abbreviationEnabled) as? Bool ?? true)
        assign(\.systemTextReplacementEnabled, defaults.bool(forKey: Keys.systemTextReplacementEnabled))
        assign(\.abbreviationUndoOnBackspaceEnabled, defaults.object(forKey: Keys.abbreviationUndoOnBackspace) as? Bool ?? true)
        assign(\.abbreviationKeepConfirmSpaceEnabled, defaults.object(forKey: Keys.abbreviationKeepConfirmSpace) as? Bool ?? true)
        assign(\.abbreviationTriggerPolicy,
               (defaults.object(forKey: Keys.abbreviationTriggerPolicy) as? String)
                   .flatMap(AbbreviationTriggerPolicy.init(rawValue:)) ?? .safe)
        assign(\.showGesturePreview, defaults.bool(forKey: Keys.showGesturePreview))
        assign(\.showSecondaryHints, defaults.object(forKey: Keys.showSecondaryHints) as? Bool ?? true)
        assign(\.hintSize, defaults.object(forKey: Keys.hintSize) as? Int ?? 1)
        assign(\.sideKeyWidthRatio, defaults.object(forKey: Keys.sideKeyWidthRatio) as? Double ?? 0.7)
        assign(\.keyboardHeightScale, defaults.object(forKey: Keys.keyboardHeightScale) as? Double ?? KeyboardMetrics.defaultKeyboardHeightScale)
        assign(\.keyboardAutoBottomInsetEnabled, defaults.object(forKey: Keys.keyboardAutoBottomInset) as? Bool ?? true)
        assign(\.keyboardExtraBottomInset, defaults.object(forKey: Keys.keyboardExtraBottomInset) as? Double ?? KeyboardMetrics.defaultExtraBottomInset)
        assign(\.showGlobeKey, defaults.object(forKey: Keys.showGlobeKey) as? Bool ?? false)
        assign(\.showDismissKeyboardKey, defaults.object(forKey: Keys.showDismissKeyboardKey) as? Bool
               ?? Self.defaultShowDismissKeyboardKey)
        assign(\.compactReturnKeyEnabled, defaults.bool(forKey: Keys.compactReturnKeyEnabled))
        assign(\.keyboardPlacement,
               (defaults.object(forKey: Keys.keyboardPlacement) as? String)
                   .flatMap(KeyboardPlacement.init(rawValue:)) ?? .full)
        assign(\.oneHandedWidthRatio, defaults.object(forKey: Keys.oneHandedWidthRatio) as? Double ?? KeyboardPlacement.defaultWidthRatio)
        assign(\.consonantDiagonalDerivationEnabled, defaults.object(forKey: Keys.consonantDiagonalDerivation) as? Bool ?? false)
        assign(\.longPressDelay, defaults.object(forKey: Keys.longPressDelay) as? Double ?? 0.5)
        assign(\.clickSoundEnabled, defaults.object(forKey: Keys.clickSoundEnabled) as? Bool ?? false)
        assign(\.customClickSoundEnabled, defaults.bool(forKey: Keys.customClickSoundEnabled))
        assign(\.customClickSound,
               (defaults.object(forKey: Keys.customClickSound) as? String)
                   .flatMap(CustomClickSound.init(rawValue:)) ?? .defaultSound)
        assign(\.clickSoundVolume, KeyboardMetrics.clampedClickSoundVolume(
            defaults.object(forKey: Keys.clickSoundVolume) as? Double ?? KeyboardMetrics.defaultClickSoundVolume))
        assign(\.customClickSoundHeadphonesUseMediaVolume, defaults.bool(forKey: Keys.customClickSoundHeadphonesUseMediaVolume))
        assign(\.showDetailedHints, defaults.object(forKey: Keys.showDetailedHints) as? Bool ?? false)
        assign(\.autoBracketEnabled, defaults.object(forKey: Keys.autoBracketEnabled) as? Bool ?? true)
        assign(\.returnToLettersAfterBracket, defaults.bool(forKey: Keys.returnToLettersAfterBracket))
        assign(\.wordDeleteEnabled, defaults.object(forKey: Keys.wordDeleteEnabled) as? Bool ?? true)
        assign(\.backspaceDeletesWholeSyllable, defaults.object(forKey: Keys.backspaceDeletesWholeSyllable) as? Bool ?? false)
        assign(\.gestureDebugLogEnabled, defaults.object(forKey: Keys.gestureDebugLogEnabled) as? Bool ?? true)
        assign(\.backspaceSpeed, defaults.object(forKey: Keys.backspaceSpeed) as? Int ?? 1)
        assign(\.wordDeleteDelay, defaults.object(forKey: Keys.wordDeleteDelay) as? Double ?? 1.5)
        assign(\.cursorMoveBySpaceDragEnabled, defaults.object(forKey: Keys.cursorMoveBySpaceDragEnabled) as? Bool ?? true)
        assign(\.cursorRepeatSpeed, defaults.object(forKey: Keys.cursorRepeatSpeed) as? Int ?? 1)
        assign(\.doubleFinalTypoFixEnabled, defaults.object(forKey: Keys.doubleFinalTypoFix) as? Bool ?? false)
        assign(\.periodOnDoubleSpaceEnabled, defaults.object(forKey: Keys.periodOnDoubleSpace) as? Bool ?? true)
        assign(\.wordSuggestionEnabled, defaults.object(forKey: Keys.wordSuggestionEnabled) as? Bool ?? false)
        assign(\.englishAutoCapitalizeEnabled, defaults.object(forKey: Keys.englishAutoCapitalize) as? Bool ?? false)
        assign(\.englishLongPressUppercaseEnabled, defaults.object(forKey: Keys.englishLongPressUppercase) as? Bool ?? true)
        assign(\.layoutCustomization, load(LayoutCustomization.self, forKey: Keys.layoutCustomization) ?? LayoutCustomization())
        assign(\.firstLaunchModalShown, defaults.bool(forKey: Keys.firstLaunchModalShown))
        assign(\.rememberLastKeyboardMode, defaults.bool(forKey: Keys.rememberLastKeyboardMode))
        assign(\.lastKeyboardLetterMode, defaults.string(forKey: Keys.lastKeyboardLetterMode) ?? "korean")
        assign(\.lastSeenWhatsNewVersion, defaults.string(forKey: Keys.lastSeenWhatsNewVersion) ?? "")
    }

    private func save<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
        postCrossProcessChange()
    }

    /// Write a primitive UserDefaults value and broadcast the change so
    /// the other process re-reads. All `didSet` paths funnel through here
    /// (or `save()` for Codable values) so we never miss a notification —
    /// previously we relied on a UserDefaults.didChangeNotification observer,
    /// which created an echo loop with darwin notifications and caused
    /// SwiftUI view churn that leaked memory in the keyboard extension.
    // MARK: - 진단 (하단 여백)

    /// 익스텐션이 마지막으로 관측한 컨테이너 지오메트리. 하단 여백이 실제로
    /// 먹었는지 / 이중으로 들어갔는지는 `bounds.height` 와 높이 제약 constant 를
    /// 나란히 봐야 판정된다 — 시뮬레이터에서는 서드파티 키보드를 띄울 수 없어
    /// 실기기 사용자가 "설정 › 입력 기록"에서 읽어 알려주는 경로가 필요하다.
    ///
    /// 설정이 아니라 **기록**이라 `@Published` / `loadAll()` 사이클 밖에 둔다.
    /// 매 레이아웃마다 발행하면 키보드 트리가 통째로 재구성된다.
    func recordKeyboardGeometryDiagnostic(_ text: String) {
        defaults.set(text, forKey: Keys.keyboardGeometryDiagnostic)
    }

    // MARK: - 진단 (전체 접근 허용)

    /// 익스텐션이 마지막으로 관측한 `hasFullAccess`. 전체 접근이 꺼져 있으면 iOS 가
    /// 익스텐션의 햅틱을 조용히 무시한다(앱스토어 리뷰 "설정했는데 진동 안 됨").
    ///
    /// ⚠️ **이 기록으로 "꺼짐"을 감지할 수는 없다.** 전체 접근이 꺼진 키보드는 App Group
    /// 자체를 못 쓰므로(Apple Extensibility Guide Table 8-1: "No shared container with
    /// containing app") `false` 기록은 앱에 도달하지 않는다. 앱이 볼 수 있는 값은
    /// `.granted` 아니면 `.unknown` 뿐이고, `.unknown` 은 "아직 안 씀" 과 "꺼져 있음" 을
    /// 구분하지 못한다 — 개발자 리포트 판독용으로만 쓰고 UI 배너의 근거로 삼지 말 것.
    /// 설정이 아니라 기록이라 `@Published` 밖.
    func recordFullAccess(_ granted: Bool) {
        // 키보드가 뜰 때마다 불리므로 값이 달라졌을 때만 공유 컨테이너에 쓴다.
        guard fullAccessStatus != (granted ? .granted : .denied) else { return }
        defaults.set(granted, forKey: Keys.fullAccessDiagnostic)
    }

    var fullAccessStatus: FullAccessStatus {
        guard defaults.object(forKey: Keys.fullAccessDiagnostic) != nil else { return .unknown }
        return defaults.bool(forKey: Keys.fullAccessDiagnostic) ? .granted : .denied
    }

    var keyboardGeometryDiagnostic: String? {
        defaults.string(forKey: Keys.keyboardGeometryDiagnostic)
    }

    /// 아래쪽 키 조기 시작이 실제로 먹었는지 (`EarlyTouchDiagnostics`, 이슈 #35). 지오메트리
    /// 진단과 같은 이유로 `@Published` 밖의 기록이다.
    func recordEarlyTouchDiagnostic(_ text: String) {
        defaults.set(text, forKey: Keys.earlyTouchDiagnostic)
    }

    var earlyTouchDiagnostic: String? {
        defaults.string(forKey: Keys.earlyTouchDiagnostic)
    }

    /// 아래쪽 누름을 SwiftUI 가 먼저 시작한(= 지연을 겪은) 마지막 실행의 기록. 다음 깨끗한
    /// 실행이 위 기록을 덮어써도 이건 남는다.
    func recordEarlyTouchDelayedDiagnostic(_ text: String) {
        defaults.set(text, forKey: Keys.earlyTouchDelayedDiagnostic)
    }

    var earlyTouchDelayedDiagnostic: String? {
        defaults.string(forKey: Keys.earlyTouchDelayedDiagnostic)
    }

    /// 영문 자동 대문자 판정의 마지막 입력값. 호스트가 캐럿 앞 문맥과 대문자화
    /// 의사를 실제로 넘겨주는지는 실기기에서만 알 수 있어(시뮬레이터는 서드파티
    /// 키보드를 못 띄운다) "설정 › 입력 기록"으로 읽어내는 경로가 필요하다.
    /// 지오메트리 진단과 같은 이유로 `@Published` 밖에 둔다.
    func recordAutoCapitalizeDiagnostic(_ text: String) {
        defaults.set(text, forKey: Keys.autoCapitalizeDiagnostic)
    }

    var autoCapitalizeDiagnostic: String? {
        defaults.string(forKey: Keys.autoCapitalizeDiagnostic)
    }

    /// 괄호 입력 후 글자 자판 · iOS 텍스트 대치의 실기기 판독용 (2026-11 실기기에서 둘 다 "안 됨" 제보 —
    /// 유닛 테스트는 통과). 키보드가 읽은 설정과 실제 결과를 시각과 함께 남긴다. 내용(단축키·문구)은 남기지 않는다.
    func recordBracketReturnDiagnostic(_ text: String) {
        defaults.set("\(Self.diagnosticStamp()) \(text)", forKey: Keys.bracketReturnDiagnostic)
    }

    var bracketReturnDiagnostic: String? { defaults.string(forKey: Keys.bracketReturnDiagnostic) }

    func recordTextReplacementDiagnostic(_ text: String) {
        defaults.set("\(Self.diagnosticStamp()) \(text)", forKey: Keys.textReplacementDiagnostic)
    }

    var textReplacementDiagnostic: String? { defaults.string(forKey: Keys.textReplacementDiagnostic) }

    private static func diagnosticStamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "MM/dd HH:mm:ss"
        return f.string(from: Date())
    }

    /// 익스텐션이 마지막으로 실측한 하단 안전영역(pt). 아직 키보드를 한 번도
    /// 띄우지 않았으면 `nil`.
    ///
    /// **메인 앱은 앱 창의 안전영역이 아니라 이 값을 써야 한다.** 둘은 다를 수
    /// 있다 — iOS 26 은 키보드 아래에 지구본 바를 직접 그려 익스텐션의 안전영역이
    /// 0 인데 앱 창은 여전히 34pt 를 보고한다. 앱 창 값으로 설정 화면과 미리보기를
    /// 그리면 실제 키보드에 없는 여백을 있다고 표시하게 된다.
    var measuredKeyboardBottomInset: Double? {
        defaults.object(forKey: Keys.keyboardMeasuredBottomInset) as? Double
    }

    func recordMeasuredBottomInset(_ value: Double) {
        defaults.set(value, forKey: Keys.keyboardMeasuredBottomInset)
    }

    private func writePrimitive(_ value: Any, forKey key: String) {
        defaults.set(value, forKey: key)
        postCrossProcessChange()
    }

    private func load<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    // MARK: - Convenience

    /// Reset all settings to defaults. Keeps every `@Published` field in
    /// sync with the per-property defaults declared above; if a new field
    /// is added, it must be reset here as well.
    func resetAll() {
        gestureSettings = .default
        themeSettings = .default
        secondaryKeyActions = SecondaryKeyAction.defaults
        // `longPressPrimaryMigrated` 는 일부러 되돌리지 않는다 — 기본 매핑은 이미 새 의미
        // (출력 == 첫 후보)라 이전이 필요 없고, false 로 돌리면 초기화 뒤 후보 순서만 바꾼
        // 사용자의 출력을 다음 `loadAll()` 이 옛 규칙으로 덮어쓴다.
        shortcutExpansionStore = ShortcutExpansionStore()
        abbreviationEnabled = true
        systemTextReplacementEnabled = false
        abbreviationUndoOnBackspaceEnabled = true
        abbreviationKeepConfirmSpaceEnabled = true
        abbreviationTriggerPolicy = .safe
        showGesturePreview = false
        showSecondaryHints = true
        hintSize = 1
        autoBracketEnabled = true
        returnToLettersAfterBracket = false
        showDetailedHints = false
        clickSoundEnabled = false
        customClickSoundEnabled = false
        customClickSound = .defaultSound
        clickSoundVolume = KeyboardMetrics.defaultClickSoundVolume
        customClickSoundHeadphonesUseMediaVolume = false
        sideKeyWidthRatio = 0.7
        keyboardHeightScale = KeyboardMetrics.defaultKeyboardHeightScale
        keyboardAutoBottomInsetEnabled = true
        keyboardExtraBottomInset = KeyboardMetrics.defaultExtraBottomInset
        showGlobeKey = false
        showDismissKeyboardKey = Self.defaultShowDismissKeyboardKey
        compactReturnKeyEnabled = false
        keyboardPlacement = .full
        oneHandedWidthRatio = KeyboardPlacement.defaultWidthRatio
        consonantDiagonalDerivationEnabled = false
        longPressDelay = 0.5
        wordDeleteEnabled = true
        backspaceDeletesWholeSyllable = false
        gestureDebugLogEnabled = true
        backspaceSpeed = 1
        wordDeleteDelay = 1.5
        cursorMoveBySpaceDragEnabled = true
        cursorRepeatSpeed = 1
        doubleFinalTypoFixEnabled = false
        periodOnDoubleSpaceEnabled = true
        wordSuggestionEnabled = false
        englishAutoCapitalizeEnabled = false
        englishLongPressUppercaseEnabled = true
        layoutCustomization = LayoutCustomization()
        firstLaunchModalShown = false
        rememberLastKeyboardMode = false
        lastKeyboardLetterMode = "korean"
        lastSeenWhatsNewVersion = ""
    }

    /// Reset gesture settings only
    func resetGestureSettings() {
        gestureSettings = .default
    }

    // MARK: - App Group sanity check (host app)

    /// Returns a localized message describing the App Group setup error,
    /// or `nil` when everything is healthy. Call from the host app at
    /// launch and surface the message via `UIAlertController` if non-nil.
    static func appGroupSetupErrorMessage() -> String? {
        guard !KeyboardSettings.shared.isUsingAppGroup else { return nil }
        return """
        설정이 저장되지 않을 수 있습니다.

        키보드 확장과 앱이 설정을 공유하는 App Group(\(appGroupId))을 \
        시스템에서 사용할 수 없습니다. 키보드 보정·약어·테마 등이 키보드에 \
        반영되지 않습니다. 앱을 재설치하거나 새 빌드를 다시 설치해 주세요.
        """
    }

    /// Get secondary action for a specific key
    func secondaryAction(forKey keyId: String) -> SecondaryKeyAction? {
        return secondaryActionIndex[keyId]
    }
}

/// 익스텐션이 기록한 전체 접근 허용 상태. `.unknown` = 기록 없음 — 키보드를 아직 안
/// 띄웠거나, 전체 접근이 꺼져 있어 기록이 공유 컨테이너에 못 미친 경우 (구분 불가).
/// `.denied` 는 익스텐션 내부 관측값이며 실제로는 앱에 거의 도달하지 않는다.
enum FullAccessStatus: Equatable {
    case unknown
    case granted
    case denied
}
