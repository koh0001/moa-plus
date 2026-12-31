import SwiftUI
import Combine

// MARK: - Shift State

enum ShiftState: Equatable {
    case off
    case on        // single shot — auto-disables after one letter
    case locked    // caps lock — stays on until tapped again
}

// MARK: - Separated State Objects (reduce unnecessary redraws)

/// Gesture-related state — only GestureOverlayView observes this
class GestureState: ObservableObject {
    @Published var activeKey: (row: Int, column: Int)?
    @Published var previewVowel: Jungseong?
    /// 누른 자음 + 미리보기 모음으로 조합될 글자 (긋기 미리보기 오버레이용, 앱스토어 리뷰 2026-11).
    /// `previewVowel` setter 가 같이 갱신한다 — 모음 키(자음 없음)·ㆍ 면 nil.
    @Published var previewSyllable: Character?
    @Published var directions: [GestureDirection] = []
    @Published var startPoint: CGPoint?
}

/// Long-press popup state — only popup overlay observes this
class PopupState: ObservableObject {
    @Published var text: String?
    @Published var candidates: [String] = []
    @Published var selectedIndex: Int = 0
}

// MARK: - ViewModel

class KeyboardViewModel: ObservableObject {
    let gestureState = GestureState()
    let popupState = PopupState()

    @Published var keyboardMode: KeyboardMode = .korean
    /// Active symbol-keypad page (0 = 숫자+상용 문장부호, 1 = 나머지 기호).
    /// Only meaningful while `keyboardMode.isSymbol`; reset to 0 whenever the
    /// symbol layer is entered/exited so re-entry always starts on page 0.
    @Published var symbolPage: Int = 0
    @Published var isSpecialCharLayerVisible: Bool = false
    @Published var shiftState: ShiftState = .off

    /// Whether iOS currently permits advancing to another keyboard
    /// (`UIInputViewController.needsInputModeSwitchKey`). Only the extension
    /// can read it, so `KeyboardViewController` pushes it here on every
    /// appearance — the user can enable a second keyboard in Settings while
    /// our extension process stays alive, and a value captured once at
    /// `viewDidLoad` would leave the globe key hidden until the process dies.
    ///
    /// 이 값이 곧 지구본 키 표시 여부다(설정 토글 없음). iOS 가 지구본을 요구하는
    /// 기기(아이패드·홈 버튼 아이폰·구버전 iOS)에서 끄면 키보드를 바꿀 수단이 사라지고,
    /// 요구하지 않는 기기(iOS 26 아이폰 — 시스템이 지구본 바를 그림)에서 켜면 중복이다.
    /// 기본 `false`: 호스트 앱 미리보기는 `KeyboardPreviewView` 가 기기로 추정해 넣는다.
    @Published var canSwitchInputMode: Bool = false

    /// 익스텐션 입력 뷰가 실제로 보고한 하단 안전영역(pt).
    ///
    /// `safeAreaInsets` 는 익스텐션 컨테이너에서만 읽히므로
    /// `KeyboardViewController` 가 레이아웃 후 여기에 밀어넣는다. 0 이면
    /// (호스트 앱 미리보기, 아직 레이아웃 전) 화면 비율 기반 추정값
    /// `KeyboardMetrics.estimatedBottomSafeInset(...)` 로 폴백한다 —
    /// 실측값이 항상 이긴다.
    @Published var bottomSafeAreaInset: CGFloat = 0

    /// Preview mode flag — when true, the slot B vowel key gesture routes to
    /// `onPreviewVowel` instead of feeding the composer/delegate. Used by the
    /// settings preview (LayoutCustomizationView) so the user can try the
    /// vowel key without affecting any text field. All other input methods
    /// (consonants, backspace, function keys) silently no-op in preview mode.
    var previewMode: Bool = false
    var onPreviewVowel: ((Jungseong) -> Void)? = nil
    /// Same as `onPreviewVowel` but also forwards the gesture start point in
    /// the named "keyboardPreview" coordinate space so callers can position
    /// UI relative to where the user touched (e.g. show a result bubble on
    /// the opposite half of the keyboard).
    var onPreviewVowelDetailed: ((Jungseong, CGPoint) -> Void)? = nil

    /// Phase markers for `onPreviewConsonantGesture` so callers (the gesture
    /// test screen) can distinguish in-flight previews from the final result
    /// without reverse-engineering the directions array. Carries the raw
    /// touch trail (`points`) and the production column id (`columnId`) so
    /// the abstract sector canvas can mirror what the user is doing on the
    /// real keyboard above without running its own gesture pipeline.
    enum PreviewGesturePhase {
        case began(startPoint: CGPoint, columnId: Int)
        case moved(currentPoint: CGPoint, points: [CGPoint], columnId: Int)
        case ended(points: [CGPoint], columnId: Int)
    }

    /// Fires from the consonant-key gesture pipeline while `previewMode` is
    /// on. Lets the gesture test screen visualise the same analyzer +
    /// resolver output the production keyboard uses, without affecting any
    /// host text field. `vowel` is the live/peek vowel during `.began`/`.moved`
    /// and the resolved final vowel on `.ended`.
    var onPreviewConsonantGesture: ((PreviewGesturePhase, [GestureDirection], Jungseong?) -> Void)? = nil

    /// Raw touch trail captured during a preview-mode consonant gesture so
    /// callers receive the full point list with each `.moved` / `.ended`
    /// phase. Reset on every `.began`.
    /// 현재 제스처가 시작된 키의 내용. `gestureStarted` 에서 1회 조회해 두고
    /// `gestureMoved`/`gestureEnded` 는 이 값만 읽는다 — 그러지 않으면 터치
    /// 포인트마다 레이아웃 배열 전체가 재생성된다. 수명은 제스처 1회이며
    /// `resetGestureState`/`dismissPopup` 이 비운다.
    private var activeKeyContent: KeyContent?
    /// 현재 제스처가 시작될 때의 모드. 롱키 후보는 이 값과 `activeKeyContent` 로 만든다 —
    /// 타이머가 울리는 시점의 모드로 다시 찾으면 누른 키가 아닌 다른 레이어의 키로 해석된다
    /// (이슈 #40). 수명은 `activeKeyContent` 와 같다.
    private var activeKeyMode: KeyboardMode?

    private var previewGesturePoints: [CGPoint] = []
    /// Last column id fed to the gesture analyzer during a preview-mode
    /// gesture. Forwarded in every preview phase so the abstract canvas
    /// can mirror the column-specific sector geometry of whichever key
    /// the user is touching on the real keyboard.
    private var previewGestureColumnId: Int = 0

    /// When `true`, the gesture overlay is always shown in Korean mode regardless
    /// of the global `showGesturePreview` setting. Set by `KeyboardPreviewView`
    /// when embedded in the gesture test screen so the direction trail is always
    /// visible while testing column-angle differences.
    var forceShowGesturePreview: Bool = false

    /// Captured at slot-B-vowel gesture start so it can be forwarded in the
    /// `onPreviewVowelDetailed` callback when the gesture ends.
    private var slotBVowelStartPoint: CGPoint = .zero

    /// Last point seen during the current slot-B-vowel gesture. `.cheonjiin`
    /// 모드가 손 뗀 위치로 3분할을 판정하므로 필요하다 — `slotBVowelGestureEnded()`
    /// 는 인자를 받지 않고(뷰 4곳 + 테스트가 그 시그니처에 묶여 있다) `DragGesture`
    /// 는 `minimumDistance: 0` 이라 탭에서도 `onChanged` 가 시작점으로 한 번 온다.
    private var slotBVowelLastPoint: CGPoint = .zero

    /// 현재 설정의 모음 키 동작.
    private var vowelKeyBehavior: VowelKeyBehavior {
        KeyboardSettings.shared.layoutCustomization.vowelKeyBehavior
    }

    /// `.cheonjiin` 3분할 판정의 가로 변위 임계. 순정 팝업에서 가운데(ㆍ) 칸과
    /// 옆 칸의 경계는 키 폭의 절반쯤인데, 사용자가 이미 조절하는 "긋기 길이"
    /// (짧게 24% / 보통 40% / 길게 60% × 중앙키 폭)와 성격이 같아 그 값을 그대로
    /// 쓴다. 기기 폭에 비례하므로 SE~Pro Max, 기능행/확장형 임베드 어디서나 동일.
    private var cheonjiinHorizontalThreshold: CGFloat {
        KeyboardSettings.shared.gestureSettings.swipeProfile.swipeLength
            .threshold(keyWidth: gestureAnalyzer.keyWidth)
    }

    /// 손 뗀 지점의 가로 순변위로 ㅣ/ㆍ/ㅡ 를 고른다. 세로 성분은 보지 않는다 —
    /// 순정 팝업의 3칸이 가로로만 나뉘어 있어 ↖ 도 ㅣ, ↑ 는 가운데(ㆍ)다.
    /// 중간에 아무리 헤매도 **최종 위치**만 반영되는 선택기(selector) 의미론이다.
    private func cheonjiinPrimitive(dx: CGFloat) -> Jungseong {
        let threshold = cheonjiinHorizontalThreshold
        if dx <= -threshold { return .ㅣ }
        if dx >= threshold { return .ㅡ }
        return .ㆍ
    }

    private var lastShiftTapTimestamp: Date?
    private static let doubleTapInterval: TimeInterval = 0.3

    /// Read-only convenience for callers that only ask "are we in a
    /// symbol layer right now?". Mode is mutated through `toggleSymbolMode()`
    /// or by assigning `keyboardMode` directly.
    var isSymbolMode: Bool { keyboardMode.isSymbol }
    @Published var isAbbreviationCandidateVisible: Bool = false
    @Published var abbreviationCandidate: ShortcutExpansion?
    @Published var abbreviationCandidates: [ShortcutExpansion] = []

    /// 단어 추천 바 자리. 설정이 켜져 있으면 후보가 없어도 **유지**한다 — 후보 유무로 바를 여닫으면
    /// 거의 매 키마다 키보드 높이가 출렁인다.
    @Published var isWordSuggestionBarVisible: Bool = false
    @Published var wordSuggestions: [String] = []
    private lazy var textChecker = UITextChecker()
    private var warmedUpSuggestionLanguages: Set<String> = []
    /// 지금 보이는 후보를 고른 단어. 고를 때 캐럿 앞 단어가 이것과 다르면 후보가 낡은 것이다.
    private var suggestionSourceToken = ""
    /// 추천으로 넣은 "단어 + 공백". 바로 뒤에 문장부호를 치면 그 공백을 거둔다(iOS 순정과 같음).
    private var pendingSuggestionSpace: String?

    /// 키보드 위 후보 줄이 차지하는가. 뷰(그리드 배분)와 컨트롤러(컨테이너 높이)가 **같은 조건**을 봐야
    /// 기능행이 안 잘린다 — 컨트롤러는 두 `@Published` 를 합쳐 같은 식으로 구독한다.
    var isCandidateBarVisible: Bool { isAbbreviationCandidateVisible || isWordSuggestionBarVisible }

    // Forwarding properties for backward compatibility.
    //
    // **동일 값 재대입을 여기서 차단한다.** `@Published` 는 값이 같아도
    // `objectWillChange` 를 발행하고, `KeyboardView` 가 `gestureState` 를 루트에서
    // `@ObservedObject` 로 관찰하므로 발행 1회 = KeyboardView.body → KeyGridView →
    // 28개 KeyView → FunctionRowView 전체 재평가다. `gestureMoved` 는 터치 포인트마다
    // 이 setter 들을 호출하는데 값이 실제로 바뀌는 건 한 번의 긋기에서 2~4회뿐이라,
    // 120Hz 200ms 긋기 기준 약 24회 리빌드 중 20여 회가 순수 낭비였다.
    // 메인 스레드가 밀리면 UIKit 이 터치를 코얼레싱/드롭해 GestureAnalyzer 가 받는
    // 샘플이 성겨지므로, 반전 획이 필요한 ㅛ(↑↓↑)·ㅠ(↓↑↓)·ㅢ 의 인식률까지 같이 나빠진다.
    //
    // 가드를 setter 에 두는 이유: 호출부(`gestureMoved` 2곳, `dismissPopup` 4곳,
    // `resetGestureState` 4곳)마다 붙이면 새 호출부가 생길 때마다 빠뜨린다.
    //
    // ⚠️ 이건 **발행 억제가 아니라 중복 제거**다. 값이 실제로 바뀌면 그대로 발행된다.
    // 억제로 바꾸면(예: 오버레이가 꺼져 있으면 previewVowel 발행 안 함) 키 위
    // 미리보기 라벨(`ConsonantKeyView:143,171,188`)이 사라진다.
    var activeKey: (row: Int, column: Int)? {
        get { gestureState.activeKey }
        set {
            // 튜플 옵셔널은 `!=` 가 합성되지 않아 직접 편다.
            switch (gestureState.activeKey, newValue) {
            case (nil, nil): return
            case let (old?, new?) where old == new: return
            default: gestureState.activeKey = newValue
            }
        }
    }
    var previewVowel: Jungseong? {
        get { gestureState.previewVowel }
        set {
            guard gestureState.previewVowel != newValue else { return }
            gestureState.previewVowel = newValue
            gestureState.previewSyllable = newValue.flatMap(previewSyllable(for:))
        }
    }

    private func previewSyllable(for vowel: Jungseong) -> Character? {
        guard case .consonant(let consonant)? = activeKeyContent, vowel != .ㆍ else { return nil }
        return HangulConstants.composeSyllable(choseong: consonant, jungseong: vowel)
    }
    var gestureDirections: [GestureDirection] {
        get { gestureState.directions }
        set {
            guard gestureState.directions != newValue else { return }
            gestureState.directions = newValue
        }
    }
    var gestureStartPoint: CGPoint? {
        get { gestureState.startPoint }
        set {
            guard gestureState.startPoint != newValue else { return }
            gestureState.startPoint = newValue
        }
    }
    // 위 `gestureState` 포워딩과 같은 이유의 중복 제거. `dismissPopup()` 은 매 제스처
    // 종료마다 이 셋을 순차 대입하는데 팝업을 띄우지 않은 제스처에서는 셋 다 이미
    // 기본값이라, 가드가 없으면 손을 뗄 때마다 발행 3회가 그냥 나간다.
    var longPressPopupText: String? {
        get { popupState.text }
        set {
            guard popupState.text != newValue else { return }
            popupState.text = newValue
        }
    }
    var longPressPopupCandidates: [String] {
        get { popupState.candidates }
        set {
            guard popupState.candidates != newValue else { return }
            popupState.candidates = newValue
        }
    }
    var longPressPopupSelectedIndex: Int {
        get { popupState.selectedIndex }
        set {
            guard popupState.selectedIndex != newValue else { return }
            popupState.selectedIndex = newValue
        }
    }

    private let composer = HangulComposer()
    private let gestureAnalyzer = GestureAnalyzer()
    private let vowelResolver = VowelResolver()
    private let abbreviationEngine = AbbreviationEngine()

    /// 직전 확장이 확정 구분자를 화면에 남겼는지. 되돌리기(`shouldRestore`)가 지울 길이를
    /// 정하는 데 쓴다 — 엔진은 확장 직후에만 복원을 요청하므로 이 값은 항상 짝이 맞는다.
    private var lastExpansionKeptDelimiter: Bool = true

    /// 엔진 트라이를 마지막으로 만든 스토어. `nil` 이면 아직 한 번도 안 만든 것이다.
    ///
    /// 예전에는 **개수**만 기억해 개수가 바뀔 때만 다시 만들었다. 그러면 앱에서 트리거·본문·
    /// 확정 방식을 고치거나, 활성화를 켜고 끄거나, 하나 지우고 하나 더하는 편집(전부 개수 불변)이
    /// 컨트롤러가 살아 있는 내내 키보드에 닿지 않는다 — 옛 트리거가 계속 터지고, 끈 단축어가
    /// 확장되고, 켠 단축어는 영영 안 터졌다 (`KeyboardViewModelAbbreviationReloadTests`).
    private var lastLoadedExpansionStore: ShortcutExpansionStore?

    /// `KeyboardSettings.$shortcutExpansionStore` 구독. 다윈 알림/`viewWillAppear` 의
    /// `loadAll()` 이 스토어를 바꾸는 즉시 엔진에 반영한다.
    private var expansionStoreCancellable: AnyCancellable?

    /// Reload abbreviation engine when settings change.
    /// Always syncs the master toggle so the user can flip the global
    /// switch without re-entering the keyboard. 트라이는 스토어가 **조금이라도**
    /// 달라졌을 때만 다시 만든다 (같으면 비교 한 번으로 끝 — `gestureEnded` 가 키마다 부른다).
    private func reloadAbbreviationEngine() {
        abbreviationEngine.delegate = self
        abbreviationEngine.isEnabled = KeyboardSettings.shared.abbreviationEnabled
        abbreviationEngine.isUndoOnBackspaceEnabled = KeyboardSettings.shared.abbreviationUndoOnBackspaceEnabled

        applyExpansionStore(KeyboardSettings.shared.shortcutExpansionStore)
    }

    private func applyExpansionStore(_ store: ShortcutExpansionStore) {
        // 키를 뗄 때마다 불린다 — 입력(스토어·토글·텍스트 대치 세대)이 그대로면 합치기 전에 끝낸다.
        // 바뀌었으면 합친 결과로 비교한다 — 텍스트 대치가 늦게 도착하거나 토글만 바뀌어도 트라이를 다시 만든다.
        let includeSystem = KeyboardSettings.shared.systemTextReplacementEnabled
        if let last = lastExpansionInputs, last.includeSystem == includeSystem,
           last.generation == systemTextReplacementsGeneration, last.store == store { return }
        lastExpansionInputs = (store, includeSystem, systemTextReplacementsGeneration)
        let merged = Self.mergedExpansionStore(
            store, systemReplacements: includeSystem ? systemTextReplacements : [])
        guard merged != lastLoadedExpansionStore else { return }
        lastLoadedExpansionStore = merged
        abbreviationEngine.loadExpansions(merged)
    }

    /// iOS 텍스트 대치 (설정 `systemTextReplacementEnabled`). 컨트롤러가 `requestSupplementaryLexicon` 으로 받아
    /// 메인 스레드에서 넣는다. 한 번 만들어 둔 값을 계속 쓴다 — 매번 만들면 UUID 가 달라 위 비교가 매 키 실패한다.
    private var systemTextReplacements: [ShortcutExpansion] = []
    private var systemTextReplacementsGeneration = 0
    private var lastExpansionInputs: (store: ShortcutExpansionStore, includeSystem: Bool, generation: Int)?

    func setSystemTextReplacements(_ pairs: [(userInput: String, documentText: String)]) {
        systemTextReplacements = Self.textReplacementExpansions(from: pairs)
        systemTextReplacementsGeneration += 1
        // 실기기 판독용 — 개수만(내용은 남기지 않는다). 같은 입력·결과(연락처 이름)가 대부분이면 텍스트 대치가 안 온 것.
        let contacts = pairs.filter { $0.userInput == $0.documentText }.count
        let userTriggers = Set(KeyboardSettings.shared.shortcutExpansionStore.expansions.map { AbbreviationEngine.foldCase($0.trigger) })
        let collided = systemTextReplacements.filter { userTriggers.contains(AbbreviationEngine.foldCase($0.trigger)) }.count
        if !previewMode {
            KeyboardSettings.shared.recordTextReplacementDiagnostic(
                "받음 \(pairs.count)개 · 연락처 \(contacts) · 사용 \(systemTextReplacements.count) (단축어와 겹쳐 뺌 \(collided)) · 단축어 \(KeyboardSettings.shared.abbreviationEnabled ? "ON" : "OFF")")
        }
        applyExpansionStore(KeyboardSettings.shared.shortcutExpansionStore)
    }

    /// 렉시콘 항목 → 단축어. 연락처 이름(입력 = 결과)·빈 값·공백 든 단축키(엔진 규칙상 트리거에 공백 불가)는 뺀다.
    static func textReplacementExpansions(from pairs: [(userInput: String, documentText: String)]) -> [ShortcutExpansion] {
        var seen = Set<String>()
        return pairs.compactMap { pair in
            guard !pair.userInput.isEmpty, !pair.documentText.isEmpty, pair.userInput != pair.documentText,
                  !pair.userInput.contains(where: \.isWhitespace),
                  seen.insert(AbbreviationEngine.foldCase(pair.userInput)).inserted else { return nil }
            return ShortcutExpansion(trigger: pair.userInput, replacement: pair.documentText)
        }
    }

    /// 사용자 단축어가 이긴다 — 같은 트리거(대소문자 무시)가 둘이면 트라이 한 노드에 두 개가 걸려 자동 확장 대신
    /// 후보 고르기가 된다. 사용자가 꺼 둔 단축어의 트리거도 텍스트 대치로 되살리지 않는다.
    static func mergedExpansionStore(_ store: ShortcutExpansionStore,
                                     systemReplacements: [ShortcutExpansion]) -> ShortcutExpansionStore {
        guard !systemReplacements.isEmpty else { return store }
        let userTriggers = Set(store.expansions.map { AbbreviationEngine.foldCase($0.trigger) })
        var merged = store
        merged.expansions += systemReplacements.filter { !userTriggers.contains(AbbreviationEngine.foldCase($0.trigger)) }
        return merged
    }

    /// 스토어가 바뀌면 다음 키를 기다리지 않고 바로 트라이를 다시 만든다.
    ///
    /// `resetGestureState()` 의 재로드만으로는 부족하다 — 그건 그리드 키를 뗄 때만 돌고,
    /// 스페이스·엔터·슬롯 B 모음 키·긋기 펑크는 거치지 않는다. 그 키들로만 친 트리거는
    /// `loadAll()` 이 새 스토어를 들여온 뒤에도 옛 트라이로 판정됐다.
    ///
    /// ⚠️ 받은 값을 그대로 넘길 것. `@Published` 는 **willSet** 에서 발행하므로 여기서
    /// `KeyboardSettings.shared.shortcutExpansionStore` 를 읽으면 아직 옛 값이다
    /// (`reloadAbbreviationEngine()` 을 부르면 조용히 아무것도 안 한다).
    /// 구독 직후의 첫 발행은 init 에서 이미 만든 스토어와 같아 비교 한 번으로 끝난다.
    private func observeExpansionStore() {
        expansionStoreCancellable = KeyboardSettings.shared.$shortcutExpansionStore
            .sink { [weak self] store in
                self?.applyExpansionStore(store)
            }
    }

    /// Tracks the last composing text to enable incremental updates
    private var lastComposingText: String = ""

    private let backspaceRepeatInitialDelay: TimeInterval
    private var isBackspacePressing = false
    private var backspaceInitialDelayTimer: Timer?
    private var backspaceRepeatTimer: Timer?
    private var backspaceAccelTimer: Timer?
    private var backspaceDeleteCount: Int = 0
    private var didHandleLongPressNumberInCurrentGesture = false
    /// Set when long-press on the English shift key has already toggled
    /// caps lock; the trailing tap (fired when the finger lifts) must be
    /// suppressed, otherwise it would call `toggleShift()` and immediately
    /// undo the lock.
    private var didHandleShiftLongPressInCurrentGesture = false

    weak var delegate: KeyboardViewModelDelegate?

    init(backspaceRepeatInitialDelay: TimeInterval = 0.4) {
        self.backspaceRepeatInitialDelay = backspaceRepeatInitialDelay
        // Restore last letter mode before first render so there is no flicker.
        let settings = KeyboardSettings.shared
        if settings.rememberLastKeyboardMode, settings.lastKeyboardLetterMode == "english" {
            keyboardMode = .english
        }
        reloadAbbreviationEngine()
        observeExpansionStore()
    }

    /// Push the live center-key width into the gesture analyzer so the
    /// proportional swipe thresholds adapt to the current device. The
    /// view layer owns the geometry; this method is the only seam.
    func setCenterKeyWidth(_ width: CGFloat) {
        guard width > 0 else { return }
        gestureAnalyzer.keyWidth = width
    }

    deinit {
        stopBackspaceRepeat()
    }

    var composingText: String {
        composer.displayText
    }

    // MARK: - Mode Toggle

    func toggleSymbolMode() {
        if previewMode { return }
        supersedeHeldGridKey()
        stopBackspaceRepeat()
        commitCurrent(fixingTypo: true)
        symbolPage = 0   // 심볼 진입/이탈 시 항상 page 0 에서 시작
        keyboardMode = keyboardMode.toggleSymbol()
    }

    /// Flip the symbol keypad between page 0 and page 1. No-op unless we're
    /// currently in a symbol mode (the toggle key only renders there).
    func toggleSymbolPage() {
        guard keyboardMode.isSymbol else { return }
        supersedeHeldGridKey()
        symbolPage = (symbolPage + 1) % KeyboardMetrics.symbolPageCount
    }

    func toggleLetterMode() {
        if previewMode { return }
        supersedeHeldGridKey()
        stopBackspaceRepeat()
        commitCurrent(fixingTypo: true)
        symbolPage = 0   // 심볼→문자 전환 시 페이지 상태 초기화
        keyboardMode = keyboardMode.toggleLetter()
        // Abbreviation engine applies in both Korean and English; reset the
        // buffer so half-typed triggers don't leak across modes.
        abbreviationEngine.resetBuffer()
        shiftState = .off  // reset shift when switching language mode
        refreshAutoCapitalization()  // 한→영 전환 직후 문장 첫 글자 판정
        persistLetterModeIfEnabled()
    }

    /// Persist the current letter mode to UserDefaults if the user opted in.
    /// Called after any operation that switches between Korean and English.
    private func persistLetterModeIfEnabled() {
        let settings = KeyboardSettings.shared
        guard settings.rememberLastKeyboardMode else { return }
        let raw = (keyboardMode.letterMode == .english) ? "english" : "korean"
        if settings.lastKeyboardLetterMode != raw {
            settings.lastKeyboardLetterMode = raw
        }
    }

    func toggleShift() {
        let now = Date()
        let isDoubleTap: Bool = {
            guard let last = lastShiftTapTimestamp else { return false }
            return now.timeIntervalSince(last) < Self.doubleTapInterval
        }()
        lastShiftTapTimestamp = now

        if isDoubleTap {
            shiftState = .locked
        } else {
            switch shiftState {
            case .off:    shiftState = .on
            case .on:     shiftState = .off
            case .locked: shiftState = .off
            }
        }
    }

    /// Set caps-lock unconditionally. Wired to long-press on the shift
    /// key — matches the platform-standard expectation that holding
    /// shift toggles the lock without needing a precise double-tap.
    /// Marks the gesture as long-press-handled so the tap fired when the
    /// finger lifts doesn't toggle the state right back off.
    /// 바깥에서는 키 정체를 확인하는 `lockShift(row:column:)` 만 부른다 (이슈 #40).
    private func lockShift() {
        guard keyboardMode == .english else { return }
        shiftState = (shiftState == .locked) ? .off : .locked
        lastShiftTapTimestamp = nil
        didHandleShiftLongPressInCurrentGesture = true
    }

    /// 그리드 시프트 키의 롱프레스 타이머 (이슈 #40). 롤오버로 먼저 확정한 키나 지금 눌린 키가
    /// 아닌 키의 늦은 타이머는 버린다 — 받으면 `didHandleShiftLongPressInCurrentGesture` 가 새로
    /// 눌린 키의 뗌을 삼킨다.
    func lockShift(row: Int, column: Int) {
        guard isActiveGridKey(row: row, column: column) else { return }
        lockShift()
    }

    /// Re-evaluate English sentence-start auto-capitalization.
    ///
    /// iOS never forwards the host field's `autocapitalizationType` to a
    /// custom keyboard, so we arm shift ourselves. Wired to
    /// `KeyboardViewController.textDidChange` (on the NEXT runloop tick —
    /// the proxy context read inside the callback itself is still stale in
    /// some hosts, which made this fire only intermittently) plus
    /// `viewWillAppear`/`viewDidAppear` for a freshly opened field.
    /// Setting `shiftState` never mutates text, so there is no re-entrancy loop.
    func refreshAutoCapitalization() {
        guard !previewMode else { return }
        guard KeyboardSettings.shared.englishAutoCapitalizeEnabled else { return }
        let before = delegate?.textBeforeCursor()
        let after = delegate?.textAfterCursor()
        let hasText = delegate?.hostHasText() ?? true
        let allows = delegate?.hostAllowsAutoCapitalization() ?? true
        let armed = shouldArmAutoCapitalization(before: before, after: after, hostHasText: hasText)
        recordAutoCapitalizeDiagnostic(before: before, hasText: hasText, allows: allows, armed: armed)

        guard keyboardMode == .english else { return }
        guard shiftState != .locked else { return }
        guard allows else { return }
        guard let armed else { return }   // 호스트가 아무 것도 말해 주지 않으면 건드리지 않는다
        let next: ShiftState = armed ? .on : .off
        if shiftState != next { shiftState = next }
    }

    /// 우리 자신의 입력 뒤에 자동 대문자를 다시 판정한다.
    ///
    /// `KeyboardViewController.textDidChange` 만으로는 부족하다 — 실기기 실측
    /// 2026-09-02: 빈 필드 진입(A1)과 시프트 자동 해제(A2)는 되는데 ". " 입력 뒤
    /// 재무장(A3)만 안 됐다. A2 는 `shiftedSymbolIfNeeded` 의 자동 해제만으로도
    /// 성립하므로, 두 결과를 합치면 **호스트가 우리 삽입에 대해서는
    /// `textDidChange` 를 발화하지 않는다**는 뜻이 된다.
    ///
    /// 다음 런루프 틱으로 미루는 이유는 `textDidChange` 쪽과 같다: 프록시의
    /// `documentContextBeforeInput` 이 방금 넣은 문자를 아직 반영하지 않았을 수 있다.
    private func scheduleAutoCapitalizationRefresh() {
        guard KeyboardSettings.shared.englishAutoCapitalizeEnabled else { return }
        guard keyboardMode == .english else { return }
        DispatchQueue.main.async { [weak self] in
            self?.refreshAutoCapitalization()
        }
    }

    /// `nil` = 판정 불가(호스트가 문맥을 주지 않음) → 시프트를 건드리지 않는다.
    ///
    /// 캐럿 앞 문맥이 `nil` 인 경우가 세 가지로 갈린다.
    /// - **빈 문서**(`hasText` false): 문장 시작이 맞다. 원 제보의 핵심 시나리오.
    /// - **문서 맨 앞**(뒤 문맥은 옴): 앞에 아무 것도 없으니 역시 문장 시작이다.
    ///   실기기 A6 실패 — 문장 시작을 탭해도 안 켜지던 원인이 여기였다.
    /// - **문맥을 아예 안 주는 호스트**(앞뒤 모두 nil + 글자는 있음, 시큐어 필드):
    ///   알 수 없으므로 판정을 포기한다.
    ///
    /// 앞뒤 nil 을 이렇게 가르는 건 `freezeComposerIfCaretMoved` 가 쓰는 것과 같은
    /// 구분법이다 (.claude/rules/host-text.md "커서 탭" 항목).
    func shouldArmAutoCapitalization(before: String?, after: String?, hostHasText: Bool) -> Bool? {
        guard let before else {
            if !hostHasText { return true }
            return after != nil ? true : nil
        }
        return Self.isSentenceStart(before)
    }

    /// True when the caret sits at the start of a sentence: an empty (or
    /// whitespace-only) context, or a terminator (`.` `!` `?`) followed by
    /// whitespace. The trailing-whitespace half matters — without it "Hi."
    /// would arm shift immediately and produce "Hi.Q".
    static func isSentenceStart(_ before: String) -> Bool {
        var trimmed = Substring(before)
        while let last = trimmed.last, last.isWhitespace { trimmed = trimmed.dropLast() }
        if trimmed.isEmpty { return true }
        guard trimmed.endIndex < before.endIndex else { return false }  // no trailing whitespace
        guard let terminator = trimmed.last else { return false }
        return terminator == "." || terminator == "!" || terminator == "?"
    }

    /// 실기기 판독용 기록. 판정에 쓴 입력값을 그대로 남긴다 — 어느 가드에서
    /// 걸렸는지가 곧 원인이다.
    private func recordAutoCapitalizeDiagnostic(before: String?, hasText: Bool, allows: Bool, armed: Bool?) {
        let ctx: String = {
            guard let before else { return "nil" }
            let tail = before.suffix(6)
            return "\"\(tail)\"(\(before.count))"
        }()
        let traits = delegate?.hostInputTraitsDebugInfo() ?? "-"
        KeyboardSettings.shared.recordAutoCapitalizeDiagnostic(
            "mode=\(keyboardMode) shift=\(shiftState) before=\(ctx) hasText=\(hasText) allows=\(allows) armed=\(armed.map(String.init(describing:)) ?? "판정불가") traits=\(traits)")
    }

    /// Apply shift to a letter symbol. Auto-releases .on to .off after consuming one letter.
    private func shiftedSymbolIfNeeded(_ symbol: String) -> String {
        guard keyboardMode == .english else { return symbol }
        switch shiftState {
        case .off:
            return symbol
        case .on:
            let result = symbol.uppercased()
            shiftState = .off
            return result
        case .locked:
            return symbol.uppercased()
        }
    }

    // MARK: - Input Methods

    func inputConsonant(_ consonant: Choseong) {
        freezeComposerIfCaretMoved()
        let action = composer.inputChoseong(consonant)
        handleComposerAction(action)
    }

    func inputVowel(_ vowel: Jungseong) {
        freezeComposerIfCaretMoved()
        let action = composer.inputJungseong(vowel)
        handleComposerAction(action)
    }

    /// Backstop for a stale composing glyph after the user moved the caret by
    /// tapping in the host field. `selectionDidChange` → `handleExternalCursorMove`
    /// is the primary signal, but some hosts bundle a `textWillChange` around a
    /// caret tap, so the controller's `isProgrammaticTextChange` gate suppresses
    /// the external-move handler and leaves the composer pointed at the OLD
    /// caret. Without this, the next keystroke's commit path re-inserts the old
    /// composing glyph at the new caret ("마지막 입력 글자 중복 삽입" bug).
    ///
    /// Our composing glyph is real inserted text at the old caret, so if the
    /// text immediately before the caret no longer ends with it, the caret has
    /// moved away. Freeze composer state — proxy-free, exactly like
    /// `handleExternalCursorMove` — so the next input starts a fresh
    /// composition at the new caret.
    ///
    /// Reset UNLESS we have positive confirmation the caret is still right after
    /// our composing glyph — i.e. `textBeforeCursor()` ends with it. Both a
    /// `nil` before-context (caret moved to the field start, where
    /// `documentContextBeforeInput` is `nil`) and a context that doesn't end with
    /// the glyph (caret moved elsewhere in the text) mean the caret is no longer
    /// after the glyph, so we freeze.
    ///
    /// Why "reset unless proven" rather than "reset only if proven moved": the
    /// host that surfaced this bug (SwiftUI `TextField` / `UITextField`) fires
    /// NO `selectionDidChange` on a caret tap — the move is silent — so the
    /// `handleExternalCursorMove` path never runs and this backstop is the only
    /// signal. On-device logs show that during normal composition
    /// `documentContextBeforeInput` ALWAYS returns the just-inserted glyph
    /// (the caret sits immediately after it right after our own insert), and it
    /// is `nil` ONLY after the user moved the caret to the field start. So the
    /// aggressive rule fixes the caret-to-start case ("가나다" → caret before 가
    /// → 라 → "다라가나다" dup) without over-resetting mid-composition.
    ///
    /// One carve-out: a host that reports NO context at all (before AND after
    /// both `nil` — opaque/secure fields, and unit-test stubs that don't
    /// implement the context methods) gives us zero evidence either way, and
    /// resetting there would break composition on every keystroke. Leave the
    /// composer alone in that case; the caret-to-front case is distinguishable
    /// because the text that was in the field shows up in the AFTER context.
    private func freezeComposerIfCaretMoved() {
        guard !lastComposingText.isEmpty else { return }
        let before = delegate?.textBeforeCursor()
        if before == nil && delegate?.textAfterCursor() == nil { return }
        if before?.hasSuffix(lastComposingText) != true {
            lastComposingText = ""
            composer.reset()
            abbreviationEngine.resetBuffer()
        }
    }

    // MARK: - Slot B Vowel Key (동작은 layoutCustomization.vowelKeyBehavior)
    //
    // `.gestureMulti` (기본): consonant-key gesture pipeline
    // (gestureStarted/Moved/Ended) 을 그대로 태우되 초성 없는 모음만 낸다.
    // GestureAnalyzer + VowelResolver 를 공유하므로 한 번의 긋기로 모든 패턴
    // (basic ㅏ/ㅓ/ㅗ/ㅜ/ㅡ/ㅣ, y-vowels ㅑ/ㅕ/ㅛ/ㅠ, diphthongs
    // ㅘ/ㅙ/ㅚ/ㅝ/ㅞ/ㅟ, ㅐ/ㅒ/ㅔ/ㅖ, ㅢ) 이 나온다. Tap (no drag) → ㆍ.
    //
    // `.cheonjiin` (순정/삼성 모아키, 이슈 #25): 분석기를 태우지 않고 손 뗀
    // 지점의 **가로 순변위**만 본다 — ← = ㅣ, → = ㅡ, 그 외(탭·상하) = ㆍ.
    // 나머지 모음은 천지인 합성으로 쌓는다.

    func slotBVowelGestureStarted(at point: CGPoint) {
        // 눌려 있던 그리드 키는 롤오버와 똑같이 먼저 정리한다 (이슈 #40 리뷰): 자기 획으로 확정하고
        // (팝업이 떠 있었으면 확정 없이 닫고) 그 손가락의 이후 신호를 버린다. 아래에서 분석기를
        // 초기화하고 `activeKey` 를 (-1,-1) 로 바꾸기 **전에** 불러야 한다 — 안 하면 그 키의 팝업
        // 뗌이 `isActiveGridKey` 에 거절돼 팝업이 다음 키 위에 남고, 흔들림이 모음 키 분석기로 들어간다.
        supersedeHeldGridKey()
        typoMarkPending = false
        keyPressFeedback()
        gestureAnalyzer.settings = KeyboardSettings.shared.gestureSettings
        vowelResolver.swipeProfile = KeyboardSettings.shared.gestureSettings.swipeProfile
        vowelResolver.compoundVowelPath = KeyboardSettings.shared.gestureSettings.compoundVowelPath
        // Slot B is not associated with any consonant column override.
        // slot B 는 자음 드래그 패턴(ㅢ 등 대각선 포함)을 쓰므로 카디널 강제 OFF.
        gestureAnalyzer.columnId = 0
        gestureAnalyzer.forceCardinalOnly = false
        gestureAnalyzer.reset()
        gestureAnalyzer.addPoint(point)
        slotBVowelStartPoint = point
        slotBVowelLastPoint = point
        // Feed gestureState so GestureOverlayView activates for slot B too.
        // Sentinel (-1, -1) marks "slot B vowel key" (not a grid cell). The
        // overlay only checks startPoint + directions, so the row/col value
        // is for internal book-keeping; the existing popup gating uses
        // popupState.text and is unaffected.
        gestureStartPoint = point
        gestureDirections = []
        previewVowel = nil
        activeKey = (row: -1, column: -1)
    }

    func slotBVowelGestureMoved(to point: CGPoint) {
        slotBVowelLastPoint = point
        if vowelKeyBehavior == .cheonjiin {
            // 미리보기는 기존 `GestureOverlayView` 경로를 그대로 쓴다. 오버레이는
            // `directions` 가 비면 아무것도 그리지 않으므로, 좌/우로 확정된
            // 구간에서만 ←/→ 한 획을 넣는다. 가운데(ㆍ)는 탭과 같은 상태라
            // 기존 8방향 모드의 탭처럼 미리보기가 없는 게 일관적이다.
            let dx = point.x - slotBVowelStartPoint.x
            switch cheonjiinPrimitive(dx: dx) {
            case .ㅣ:
                gestureDirections = [.left]
                previewVowel = .ㅣ
            case .ㅡ:
                gestureDirections = [.right]
                previewVowel = .ㅡ
            default:
                gestureDirections = []
                previewVowel = nil
            }
            return
        }
        gestureAnalyzer.addPoint(point)
        let directions = gestureAnalyzer.getDirections()
        gestureDirections = directions
        // Slot B is a bare-vowel key (no consonant prefix); the resolver's
        // pattern trie still gives the best matching Jungseong for preview.
        previewVowel = vowelResolver.peekVowel(
            directions: directions,
            firstStrokeCardinal: gestureAnalyzer.currentFirstStrokeCardinal())
    }

    /// 슬롯 B 를 뗄 때 `activeKey` 는 **아직 슬롯 B 의 것일 때만** 지운다 (이슈 #40 리뷰). 모음 키를
    /// 누른 채 그리드 키를 누르면 그 키가 주인이 되는데, 여기서 지우면 그 키의 롱키 타이머·팝업
    /// 드래그·팝업 뗌이 `isActiveGridKey` 에 거절돼 팝업이 닫히지 않고 다음 키 위에 남는다.
    private func releaseSlotBActiveKey() {
        if let active = activeKey, active.row < 0 { activeKey = nil }
    }

    func slotBVowelGestureEnded() {
        if vowelKeyBehavior == .cheonjiin {
            let dx = slotBVowelLastPoint.x - slotBVowelStartPoint.x
            let primitive = cheonjiinPrimitive(dx: dx)
            gestureAnalyzer.reset()
            releaseSlotBActiveKey()
            gestureStartPoint = nil
            gestureDirections = []
            previewVowel = nil
            if previewMode {
                emitPreviewVowel(primitive)
            } else {
                inputVowel(primitive)
            }
            return
        }
        let (directions, firstStrokeCardinal) = gestureAnalyzer.finalizeGestureDetailed()
        gestureAnalyzer.reset()
        // Clear gestureState so the overlay disappears.
        releaseSlotBActiveKey()
        gestureStartPoint = nil
        gestureDirections = []
        previewVowel = nil
        if directions.isEmpty {
            // Tap with no drag → ㆍ (pending), matches prior behaviour.
            if previewMode {
                emitPreviewVowel(.ㆍ)
            } else {
                inputVowel(.ㆍ)
            }
            return
        }
        let resolution = vowelResolver.resolve(directions: directions,
                                               firstStrokeCardinal: firstStrokeCardinal)
        if let vowel = resolution.vowel {
            if previewMode {
                emitPreviewVowel(vowel)
            } else {
                inputVowel(vowel)
            }
        }
    }

    /// Fan-out for preview-mode vowel emission. Calls both the legacy
    /// `onPreviewVowel` and the detailed variant that forwards the gesture
    /// start point so callers (LayoutCustomizationView) can position UI
    /// relative to the user's touch.
    private func emitPreviewVowel(_ vowel: Jungseong) {
        onPreviewVowel?(vowel)
        onPreviewVowelDetailed?(vowel, slotBVowelStartPoint)
    }

    /// Input a vowel primitive (천지인 ㅣ/ㅡ/ㆍ).
    /// All three feed the Hangul composer as `Jungseong` values; ㆍ is held
    /// as a transient pending vowel that combines with subsequent input
    /// (ㆍ + ㅣ = ㅓ, ㅣ + ㆍ = ㅏ, …). See HangulComposer.combineVowels.
    func inputVowelPrimitive(_ primitive: VowelPrimitiveType) {
        let vowel: Jungseong
        switch primitive {
        case .bar:  vowel = .ㅣ
        case .dash: vowel = .ㅡ
        case .dot:  vowel = .ㆍ
        }
        inputVowel(vowel)
    }

    private static let bracketPairs: [String: String] = [
        "(": ")", "[": "]", "{": "}", "<": ">",
        "「": "」", "『": "』", "《": "》", "【": "】", "〔": "〕"
    ]

    func inputSymbol(_ symbol: String, bypassAutoBracket: Bool = false) {
        typoMarkPending = false
        if previewMode { return }
        let resolved = shiftedSymbolIfNeeded(symbol)
        commitCurrent(fixingTypo: true)
        // 추천 단어 뒤 자동 공백에 문장부호가 오면 공백을 거둔다 — "감사합니다 ." 방지.
        if let pending = pendingSuggestionSpace, [".", ",", "!", "?"].contains(resolved),
           delegate?.textBeforeCursor()?.hasSuffix(pending) == true {
            delegate?.deleteBackward()
        }
        pendingSuggestionSpace = nil
        if !bypassAutoBracket && insertWithAutoBracket(resolved) {
            // Bracket pair inserted with cursor positioned
        } else {
            delegate?.insertText(resolved)
        }
        if resolved.count == 1, let char = resolved.first {
            abbreviationEngine.processCharacter(char)
        }
        scheduleAutoCapitalizationRefresh()
    }

    func inputNumber(_ number: String) {
        typoMarkPending = false
        if previewMode { return }
        commitCurrent(fixingTypo: true)
        if insertWithAutoBracket(number) {
            // Bracket pair inserted
        } else {
            delegate?.insertText(number)
        }
        scheduleAutoCapitalizationRefresh()
    }

    /// Insert opening bracket + closing bracket, then move cursor back between them.
    /// Returns true if auto-bracket was applied.
    private func insertWithAutoBracket(_ text: String) -> Bool {
        guard KeyboardSettings.shared.autoBracketEnabled,
              let closing = Self.bracketPairs[text] else { return false }
        delegate?.insertText(text + closing)
        // Move cursor back 1 position (between the brackets)
        if let vc = delegate as? KeyboardViewController {
            vc.textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        }
        return true
    }

    /// 롱키 타이머가 울렸다 — 팝업을 연다. 받았으면 `true` (키 뷰는 그때만 팝업 모드로 간다).
    ///
    /// **키 위치를 함께 받는다** (이슈 #40). 타이머는 키 뷰마다 따로 돌아서, 누른 뒤 다른 키가
    /// 눌리거나(두 엄지 롤오버 — 앞 키는 `supersedeActiveGesture` 로 이미 확정됐다) 한/영·123 으로
    /// 레이어가 바뀐 뒤에도 울린다. 예전에는 그 시점의 `activeKey`·`keyboardMode` 로 후보를 찾아
    /// 새 키의 후보로 팝업을 열고(ㅈ 을 누른 채 ㄱ → ㅈ 을 떼면 "9", ㄱ 은 사라짐) 다른 레이어의
    /// 같은 칸으로 해석했다(ㅈ 을 누른 채 123 → "$"). 지금 눌린 키가 아니면 버린다.
    ///
    /// 후보는 누를 때 잡아 둔 키 내용·모드(`activeKeyContent`/`activeKeyMode`)로 그리드와 **같은
    /// 함수**(`KeyGridView.longPressBinding`)에서 만든다. 액션이 없는 자리(영문 letter 대문자,
    /// 대체 문자 없는 심볼)는 넘겨받은 `number` 하나가 팝업 텍스트이자 결과다.
    @discardableResult
    func inputLongPressNumber(_ number: String, row: Int, column: Int) -> Bool {
        guard isActiveGridKey(row: row, column: column) else { return false }
        didHandleLongPressNumberInCurrentGesture = true

        let settings = KeyboardSettings.shared
        let mode = activeKeyMode ?? keyboardMode
        let action = KeyGridView.longPressBinding(
            content: activeKeyContent, row: row, column: column, mode: mode,
            layout: settings.layoutCustomization,
            englishLongPressUppercase: settings.englishLongPressUppercaseEnabled,
            storedAction: { settings.secondaryAction(forKey: $0) }
        ).action

        if let action {
            // 그대로 떼면 첫 후보가 들어가므로 후보는 `effectiveCandidates` 하나에서만 만든다
            // (이슈 #37 — 예전에는 `popupOutputs[0]` 이 들어가 롱프레스 출력이 무시됐다).
            // 괄호 자동 닫기의 닫는 괄호 필터는 문자 모드에서만, 그리고 맨 앞 글자(롱프레스
            // 출력)는 빼지 않는다. 팝업 오버레이는 이 배열을 그대로 그린다.
            let shouldFilter = SecondaryKeyAction.filtersClosingBrackets(
                autoBracketEnabled: settings.autoBracketEnabled, mode: mode)
            longPressPopupCandidates = action.effectiveCandidates(filteringClosingBrackets: shouldFilter)
            longPressPopupSelectedIndex = 0
        }

        longPressPopupText = number
        // 팝업이 실제로 열린 순간 한 번 (이슈 #41 — 설정의 "롱프레스 팝업" 햅틱은 예전에 호출부가
        // 없었다). 거른 타이머(위 guard)는 팝업을 열지 않으므로 울리지 않는다.
        if !previewMode { delegate?.triggerLongPressFeedback() }
        // Don't input yet - wait for drag selection or release
        return true
    }

    /// Whether the active key is on the right edge (column 5 or 6) — drag direction is reversed
    private var isRightEdgeKey: Bool {
        guard let col = activeKey?.column else { return false }
        return col >= 5
    }

    /// 팝업 후보 위를 끄는 중. 팝업을 연 키가 아닌 손가락(롤오버로 먼저 확정한 키 등)의 드래그는
    /// 새 키의 선택을 움직이면 안 되므로 버린다 (이슈 #40).
    func updatePopupSelection(row: Int, column: Int, translationX: CGFloat) {
        guard isActiveGridKey(row: row, column: column) else { return }
        guard !longPressPopupCandidates.isEmpty else { return }
        let cellWidth: CGFloat = 40
        // Right-edge keys: left drag = next candidate (negate translationX)
        let effectiveX = isRightEdgeKey ? -translationX : translationX
        let index = Int(effectiveX / cellWidth)
        let clamped = max(0, min(index, longPressPopupCandidates.count - 1))
        if clamped != longPressPopupSelectedIndex {
            longPressPopupSelectedIndex = clamped
            HapticManager.shared.playTap()
        }
    }

    /// 팝업을 띄운 키에서 손을 뗐다 — 고른 후보를 넣는다.
    ///
    /// 팝업이 떠 있던 앞 키가 롤오버·레이어 전환으로 먼저 정리된 뒤 뒤늦게 떼는 경우가 있다.
    /// 예전에는 그 뗌이 `dismissPopup()` 으로 **새로 눌린 키**의 `activeKey` 를 지워, 새 키의
    /// 롱키가 팝업 없이 글자만 넣었다 (이슈 #40). 그런 키의 뗌은 롤오버 기록만 지우고 끝낸다.
    func confirmPopupSelection(row: Int, column: Int) {
        if let i = supersededKeys.firstIndex(where: { $0.row == row && $0.column == column }) {
            supersededKeys.remove(at: i)
            return
        }
        guard isActiveGridKey(row: row, column: column) else { return }
        let mode = activeKeyMode ?? keyboardMode
        if !longPressPopupCandidates.isEmpty {
            let selected = longPressPopupCandidates[longPressPopupSelectedIndex]
            inputNumber(selected)
        } else if let text = longPressPopupText {
            // English letter long-press (uppercase) goes through inputSymbol,
            // not inputNumber: only that path feeds the abbreviation trie and
            // consumes a pending `.on` shift. Without it, long-pressing the
            // first letter of a sentence would leave shift armed and turn the
            // NEXT tap uppercase too ("QUick").
            if mode == .english, text.count == 1, text.first?.isLetter == true {
                inputSymbol(text, bypassAutoBracket: true)
            } else {
                inputNumber(text)
            }
        }
        dismissPopup()
    }

    func dismissPopup() {
        longPressPopupText = nil
        longPressPopupCandidates = []
        longPressPopupSelectedIndex = 0
        // Reset gesture visual state so hints restore immediately after popup ends
        activeKey = nil
        activeKeyContent = nil
        activeKeyMode = nil
        previewVowel = nil
        gestureDirections = []
        gestureStartPoint = nil
    }

    func deleteBackward() {
        if previewMode { return }
        if typoMarkPending {
            typoMarkPending = false
            GestureDebugLog.markLastLineDeleted()
        }
        // A caret tap can leave the composer pointed at the old glyph; freeze it
        // first so backspace acts at the current caret, not on stale state.
        freezeComposerIfCaretMoved()
        if abbreviationEngine.processBackspace() {
            keyPressFeedback(.delete)
            return
        }
        let action = composer.deleteBackward(
            wholeSyllable: KeyboardSettings.shared.backspaceDeletesWholeSyllable)
        if action == .none {
            delegate?.deleteBackward()
        } else {
            handleComposerAction(action)
        }
        keyPressFeedback(.delete)
        scheduleAutoCapitalizationRefresh()
    }

    func inputSpace() {
        typoMarkPending = false
        if previewMode { return }
        // Commit composing text first (feeds abbreviation engine via commitCurrent)
        commitCurrent(fixingTypo: true)
        // An abbreviation that just expanded already inserted its own trailing
        // space (`replacement + " "`). Snapshot that BEFORE processCharacter
        // clears the flag: otherwise this space would be read as the user's
        // *first* space and the double-space→period shortcut would turn it into
        // ". " (e.g. "하트 " + space → "하트. "). commitCurrent() only clears the
        // flag when there was composing text to flush, so typing anything after
        // the expansion restores normal period behavior.
        let didJustExpandAbbreviation = abbreviationEngine.canRestoreLastExpansion
        // Process delimiter - if abbreviation matches, delegate handles replacement
        // The engine's delegate callback will insert replacement + delimiter
        abbreviationEngine.processCharacter(" ")
        // If no abbreviation matched, either apply the double-space → period
        // shortcut or insert a plain space.
        if !abbreviationEngine.canRestoreLastExpansion {
            if didJustExpandAbbreviation || !applyPeriodShortcut() {
                delegate?.insertText(" ")
            }
        }
        scheduleAutoCapitalizationRefresh()
    }

    /// Double-space → period. When the user presses space and the text already
    /// ends with `<letter-or-digit><space>`, replace that trailing space with
    /// ". " — mirrors the iOS system keyboard shortcut. Returns true when the
    /// shortcut fired so the caller skips the plain space insertion.
    private func applyPeriodShortcut() -> Bool {
        guard KeyboardSettings.shared.periodOnDoubleSpaceEnabled else { return false }
        guard let before = delegate?.textBeforeCursor(), before.hasSuffix(" ") else { return false }
        // The character before the trailing space must be a letter or digit:
        // skips line starts, runs of spaces, and existing punctuation (so
        // "안녕. " + space doesn't become "안녕.. ").
        guard let preceding = before.dropLast().last,
              preceding.isLetter || preceding.isNumber else { return false }
        delegate?.deleteBackward()      // remove the existing trailing space
        delegate?.insertText(". ")
        return true
    }

    func inputReturn() {
        typoMarkPending = false
        if previewMode { return }
        commitCurrent(fixingTypo: true)
        abbreviationEngine.processCharacter("\n")
        if !abbreviationEngine.canRestoreLastExpansion {
            delegate?.insertText("\n")
        }
        scheduleAutoCapitalizationRefresh()
    }

    func switchKeyboard() {
        stopBackspaceRepeat()
        commitCurrent(fixingTypo: true)
        delegate?.switchToNextKeyboard()
    }

    /// 키보드 내림 키 (이슈 #51). 지구본과 같이 조합 중인 글자를 먼저 확정한다 — 키보드를 다시
    /// 띄웠을 때 조합 상태가 남아 있으면 다음 입력이 지워진 글자를 되살린다.
    func dismissKeyboard() {
        typoMarkPending = false
        stopBackspaceRepeat()
        commitCurrent(fixingTypo: true)
        delegate?.hideKeyboard()
    }

    /// Move cursor by character offset.
    /// Treats the currently composing character as committed (frozen at old cursor position),
    /// resets composer + abbreviation buffer, then asks delegate to adjust proxy cursor.
    func moveCursor(by offset: Int) {
        typoMarkPending = false
        guard offset != 0 else { return }
        // Freeze any in-progress composition at its current screen position.
        // commitCurrent() clears internal state without touching the proxy.
        commitCurrent()
        // Cursor moves invalidate abbreviation context — reset trie matching state.
        abbreviationEngine.resetBuffer()
        delegate?.moveCursor(by: offset)
        scheduleAutoCapitalizationRefresh()
    }

    /// The user moved the caret by tapping directly in the host text field
    /// (not via our space-drag / `moveCursor`). iOS has already repositioned
    /// the caret, and the in-progress composing glyph is already rendered as
    /// plain text at its OLD position. Freeze composer state so the next
    /// keystroke starts a fresh composition at the new caret.
    ///
    /// Must NOT touch the proxy (no delete/insert/cursor move): the glyph is
    /// already committed visually, and `updateComposingText`'s delete+insert
    /// simulation is relative to the *current* caret — editing here would
    /// corrupt text at the new position (the "안욥하세욥" bug). `commitCurrent`
    /// is proxy-free and idempotent, so wiring this to `selectionDidChange`
    /// (which also fires for our own programmatic moves) stays safe.
    func handleExternalCursorMove() {
        commitCurrent()
        abbreviationEngine.resetBuffer()
        scheduleAutoCapitalizationRefresh()
    }

    // MARK: - 단어 추천

    /// 캐럿 앞 단어의 완성 후보를 다시 고른다. 후보는 iOS 내장 `UITextChecker` — 공식 언어 목록에 한국어가
    /// 없지만 "ko_KR" 완성어는 자모 단위로 동작한다(안 → 아니·아니면, 감ㅅ → 감사…).
    /// 실기기 실측(iOS 27.2.1): 언어별 첫 호출 ~100ms, 이후 ~7ms, 메모리 +2MB. 메인 스레드 전용
    /// API(NS_SWIFT_UI_ACTOR)라 백그라운드로 못 뺀다. 컨트롤러가 우리 입력·호스트 편집 뒤 **다음 런루프 틱**에
    /// 부른다 — 자동 대문자와 같은 이유(콜백 안에서는 방금 넣은 글자가 문맥에 아직 없다).
    func refreshWordSuggestions() {
        // 추천으로 넣은 공백 뒤에 다른 걸 쳤으면 "문장부호 앞 공백 거두기" 대상이 아니다.
        if let pending = pendingSuggestionSpace, delegate?.textBeforeCursor()?.hasSuffix(pending) != true {
            pendingSuggestionSpace = nil
        }
        guard updateWordSuggestionBarVisibility(), !keyboardMode.isSymbol else { return setWordSuggestions([]) }

        let language = keyboardMode == .english ? "en_US" : "ko_KR"
        if warmedUpSuggestionLanguages.insert(language).inserted {
            // 언어별 첫 호출 비용을 키보드가 뜰 때·언어를 바꿀 때 미리 치러 둔다 — 첫 글자에서 멈추지 않게.
            _ = textChecker.completions(forPartialWordRange: NSRange(location: 0, length: 1),
                                        in: language == "ko_KR" ? "가" : "a", language: language)
        }
        let token = currentSuggestionToken()
        suggestionSourceToken = token
        guard !token.isEmpty else { return setWordSuggestions([]) }
        let range = NSRange(location: 0, length: (token as NSString).length)
        let capitalize = token.first?.isUppercase == true
        let words = (textChecker.completions(forPartialWordRange: range, in: token, language: language) ?? [])
            .map { capitalize ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }
            .filter { $0.caseInsensitiveCompare(token) != .orderedSame }
            .prefix(3)
        setWordSuggestions(Array(words))
    }

    /// 추천 바 자리만 판정한다(가벼움 — 사전 조회 없음). 컨트롤러가 `viewWillAppear` 에서 높이를 계산하기
    /// **전에** 동기로 불러야 키보드가 뜬 뒤 한 번 더 커지지 않는다.
    /// 이메일·URL·숫자·비밀번호 칸 판정은 자동 대문자와 같은 기준 — 사전 단어가 틀린 입력란이다.
    @discardableResult
    func updateWordSuggestionBarVisibility() -> Bool {
        let enabled = !previewMode
            && KeyboardSettings.shared.wordSuggestionEnabled
            && (delegate?.hostAllowsAutoCapitalization() ?? true)
        if isWordSuggestionBarVisible != enabled { isWordSuggestionBarVisible = enabled }
        return enabled
    }

    /// 추천 단어를 고른다: 캐럿 앞 단어를 지우고 추천 + 공백을 넣는다.
    func acceptWordSuggestion(_ word: String) {
        typoMarkPending = false
        guard !previewMode else { return }
        // 후보를 고른 단어가 아직 캐럿 앞에 있을 때만 바꾼다. 캐럿 탭을 알리지 않는 호스트(SwiftUI TextField 등)
        // 에서는 낡은 후보가 남아 다른 단어를 지울 수 있다 — 그때는 후보만 새로 고친다.
        let token = currentSuggestionToken()
        guard !token.isEmpty, token == suggestionSourceToken else { return refreshWordSuggestions() }
        // 조합 중 글자는 이미 화면에 있다(delete+insert 시뮬레이션) — 상태만 확정한 뒤 지운다.
        commitCurrent()
        abbreviationEngine.resetBuffer()
        for _ in 0..<token.count { delegate?.deleteBackward() }
        delegate?.insertText(word + " ")
        pendingSuggestionSpace = word + " "
        delegate?.triggerHapticFeedback()
        setWordSuggestions([])
        scheduleAutoCapitalizationRefresh()
    }

    /// 추천 대상 단어. 선택 영역이 있거나 캐럿이 단어 중간이면 없음 — 그때 지우면 선택·뒷부분이 깨진다
    /// ("hel|lo" → "hello lo").
    private func currentSuggestionToken() -> String {
        if delegate?.hostHasSelection() == true { return "" }
        if let next = delegate?.textAfterCursor()?.first, Self.isWordCharacter(next) { return "" }
        return Self.wordSuggestionToken(before: delegate?.textBeforeCursor())
    }

    /// 캐럿 바로 앞 단어 — 끝에서부터 글자(한글 음절·자모·영문)와 아포스트로피(don't)가 이어지는 구간.
    /// 앞쪽 따옴표('감사)는 단어가 아니므로 뺀다.
    static func wordSuggestionToken(before: String?) -> String {
        let run = (before ?? "").reversed().prefix(while: isWordCharacter).reversed()
        return String(run.drop { $0 == "'" || $0 == "’" })
    }

    /// 순수 함수 — `prefix(while:)` 에 넘기므로 메인 액터 격리를 풀어 둔다(기본 격리 MainActor 경고).
    nonisolated private static func isWordCharacter(_ c: Character) -> Bool {
        c.isLetter || c == "'" || c == "’"
    }

    private func setWordSuggestions(_ words: [String]) {
        if wordSuggestions != words { wordSuggestions = words }
    }

    func toggleSpecialCharLayer() {
        isSpecialCharLayerVisible.toggle()
        if isSpecialCharLayerVisible {
            HapticManager.shared.playLayerSwitch()
        }
    }

    func confirmAbbreviation(_ expansion: ShortcutExpansion? = nil) {
        if let expansion = expansion {
            // Confirm specific candidate from multi-choice
            abbreviationEngine.confirmSpecificCandidate(expansion)
        } else {
            abbreviationEngine.confirmPendingCandidate()
        }
        isAbbreviationCandidateVisible = false
        abbreviationCandidate = nil
        abbreviationCandidates = []
    }

    func dismissAbbreviation() {
        abbreviationEngine.dismissPendingCandidate()
        isAbbreviationCandidateVisible = false
        abbreviationCandidate = nil
    }

    func beginBackspacePress() {
        if previewMode { return }
        guard !isBackspacePressing else { return }

        isBackspacePressing = true
        deleteBackward()  // Immediate delete on touch-down.
        startBackspaceRepeat()
    }

    func endBackspacePress() {
        stopBackspaceRepeat()
    }

    // MARK: - Gesture Handling

    /// 방금 긋기를 제스처 로그에 기록했고 아직 다른 입력이 없다 — 다음 입력이
    /// 백스페이스면 그 줄을 오타 후보(`GestureDebugLog.deletedMark`)로 표시한다.
    /// 다른 입력(키·스페이스·기호·엔터·커서 이동)이 오면 지운다.
    private(set) var typoMarkPending = false

    /// 롤오버로 먼저 확정한 키들. 그 키 손가락이 뒤늦게 보내는 move/end/cancel 은 무시한다.
    /// 배열인 이유: 세 손가락 이상이 겹칠 수도 있다(드물다).
    private var supersededKeys: [(row: Int, column: Int)] = []

    private func isSuperseded(row: Int, column: Int) -> Bool {
        supersededKeys.contains { $0.row == row && $0.column == column }
    }

    /// 이 그리드 키가 지금 진행 중인 제스처의 주인인가 — 롱키·팝업 콜백의 문 (이슈 #40).
    /// 롤오버로 먼저 확정한 키, 상태가 이미 정리된 키(레이어 전환·`resetGestureState`)의 늦은
    /// 콜백은 여기서 걸러진다. 슬롯 B(`row == -1`)는 그리드 키가 아니므로 항상 거짓.
    private func isActiveGridKey(row: Int, column: Int) -> Bool {
        guard let active = activeKey, active.row >= 0 else { return false }
        return active.row == row && active.column == column && !isSuperseded(row: row, column: column)
    }

    /// **다른** 그리드 키가 지금 제스처의 주인인가 — 이 키는 롤오버 기록에도 없는 낡은 키다
    /// (그 사이 `resetGestureState` 로 상태가 정리된 뒤 새 키가 눌린 경우, 이슈 #40 리뷰). 그런 키의
    /// 이동·뗌은 새 키의 분석기·억제 플래그·`activeKey` 를 건드리면 안 된다 — 뗌이 새 키의 분석기로
    /// 이 키를 넣고 새 키의 상태를 지워 "ㅇㄴ" 이 되거나, 새 키의 팝업 플래그를 가져가 팝업과 결과를 지운다.
    ///
    /// 슬롯 B(`activeKey.row == -1`)는 **제외**한다: 그리드 키 → 모음 키 롤오버에서 그리드 키의 뗌을
    /// 버리면 안 된다(그 키는 모음 키를 누를 때 롤오버로 확정되지만, 그 경로가 빠져도 글자가 사라지지
    /// 않게). `cancelGesture` 의 문은 슬롯 B 도 막는다 — 취소는 입력을 만들지 않으므로.
    private func isStaleGridKey(row: Int, column: Int) -> Bool {
        guard let active = activeKey, active.row >= 0 else { return false }
        return !(active.row == row && active.column == column)
    }

    /// 두 엄지 롤오버 (이슈 #31/#32): 앞 키를 떼기 전에 다른 그리드 키가 눌리면, 앞 키를
    /// **그때까지 자기 손가락이 그은 만큼**으로 먼저 확정하고 그 손가락의 이후 신호는 버린다.
    ///
    /// 이 처리가 없으면 긋기 상태가 하나뿐이라 새 키가 상태를 덮어쓰고, 아직 눌린 앞 키
    /// 손가락의 미세한 흔들림이 새 키 위치에서 시작한 긋기로 들어가 키 몇 개 거리의 긴
    /// 긋기가 된다 — 제보 로그 `[ㄴ] raw ←225(178°) ⇒ ㅓ`, "는" → "너ㅡㄴ".
    /// 슬롯 B 모음 키(`activeKey.row == -1`)는 자체 파이프라인이라 건드리지 않는다.
    private func supersedeActiveGesture(byRow row: Int, column: Int) {
        guard let prev = activeKey, !(prev.row == row && prev.column == column) else { return }
        supersedeHeldGridKey()
    }

    /// 눌려 있는 그리드 키를 **지금 레이어·자기 획으로** 먼저 확정하고(팝업이 떠 있었으면 확정 없이
    /// 닫는다) 롤오버 기록에 넣어 그 손가락의 이후 신호를 버린다. 부르는 곳은 셋이다.
    /// - 롤오버(`supersedeActiveGesture(byRow:column:)`) — 같은 키 재누름만 거른 뒤.
    /// - 레이어 전환(한/영·123·#+=, 이슈 #40): 안 하면 그 키의 롱키 타이머·뗌이 새 레이어의 같은
    ///   칸으로 해석된다 — ㅈ 을 누른 채 123 을 누르면 "$"(심볼 (1,2) = 4 의 대체 문자), 롱키 없이
    ///   떼도 "4". 떠 있던 팝업은 새 모드로 후보를 다시 걸러 빈 칸·엉뚱한 자리에 남았다. 모드·페이지를
    ///   바꾸기 **전에** 불러야 한다.
    /// - 슬롯 B 모음 키 누름(이슈 #40 리뷰): 슬롯 B 는 `activeKey` 를 (-1,-1) 로 바꾸므로, 안 하면 그
    ///   키의 팝업 뗌이 거절돼 팝업이 다음 키 위에 남는다. 분석기를 초기화하기 **전에** 불러야 한다.
    /// 슬롯 B 자신(`activeKey.row == -1`)은 그리드 키가 아니므로 건드리지 않는다.
    private func supersedeHeldGridKey() {
        guard let prev = activeKey, prev.row >= 0 else { return }
        if popupState.text != nil {
            // 롱프레스 팝업을 띄운 채 다른 키를 누른 경우 — 팝업 후보를 고른 게 아니므로 확정하지 않는다.
            resetGestureState()
        } else {
            gestureEnded(row: prev.row, column: prev.column)
        }
        supersededKeys.append(prev)
    }

    func gestureStarted(row: Int, column: Int, at point: CGPoint) {
        // 같은 키를 다시 누르면 지난 롤오버 기록은 의미가 없다(그 손가락은 이미 뗐다).
        supersededKeys.removeAll { $0.row == row && $0.column == column }
        supersedeActiveGesture(byRow: row, column: column)
        typoMarkPending = false
        keyPressFeedback()
        didHandleLongPressNumberInCurrentGesture = false
        didHandleShiftLongPressInCurrentGesture = false
        activeKey = (row, column)
        gestureStartPoint = point
        gestureAnalyzer.settings = KeyboardSettings.shared.gestureSettings
        vowelResolver.swipeProfile = KeyboardSettings.shared.gestureSettings.swipeProfile
        vowelResolver.compoundVowelPath = KeyboardSettings.shared.gestureSettings.compoundVowelPath
        // 활성 키의 내용은 한 제스처 동안 바뀌지 않으므로 여기서 한 번만 조회한다.
        // `keyContent` 는 캐시가 없어 호출마다 `activeLayout` → `koreanLayout` 을 타고
        // 4개 행 배열 + leftCol 배열 + KeyContent 28개를 새로 만든다. 이걸
        // `gestureMoved` 가 터치 포인트마다 반복하고 있었다(120Hz 긋기 1회 = 배열
        // 약 144개, KeyContent 약 672개의 순수 낭비 할당). 익스텐션 ~30MB 한계에서
        // 단명 할당은 그대로 allocator 압박이 된다.
        //
        // 캐시 수명은 **제스처 1회**다. `gestureStarted` 가 항상 새로 채우고
        // `resetGestureState`/`dismissPopup` 이 비우므로, 모드나 심볼 페이지가 바뀌어도
        // 다음 제스처는 반드시 새 값으로 시작한다 — 안 비우면 한/영·123 전환 직후
        // 첫 제스처가 이전 레이아웃으로 해석된다.
        let content = KeyboardMetrics.keyContent(
            at: row, column: column, mode: keyboardMode,
            layout: KeyboardSettings.shared.layoutCustomization, symbolPage: symbolPage)
        activeKeyContent = content
        activeKeyMode = keyboardMode
        // Set columnId before reset() so per-column correction applies from the first touch point.
        // reset() does not clear columnId, but we set it here to prevent leaking the previous key's value.
        if keyboardMode == .korean, let content {
            switch content {
            case .consonant(let consonant):
                gestureAnalyzer.columnId = KeyboardMetrics.columnIndex(for: consonant)
                gestureAnalyzer.forceCardinalOnly = false
            case .vowelPrimitive:
                // ㅣ/ㅡ 키는 4방향 파생모음만 쓰므로 카디널 스냅으로 인식해
                // 기운 긋기(↖↗↙↘)가 의도한 ←→↑↓ 로 가게 한다.
                gestureAnalyzer.columnId = 0
                gestureAnalyzer.forceCardinalOnly = true
            default:
                gestureAnalyzer.columnId = 0
                gestureAnalyzer.forceCardinalOnly = false
            }
        } else {
            gestureAnalyzer.columnId = 0
            gestureAnalyzer.forceCardinalOnly = false
        }
        gestureAnalyzer.reset()
        gestureAnalyzer.addPoint(point)
        gestureDirections = []
        previewVowel = nil
        // Gesture observation fires whenever the callback is set, independent
        // of `previewMode`. The gesture test screen wires this callback while
        // running in production input mode so the sector canvas can mirror
        // the user's stroke even though the keyboard is also inserting text.
        if onPreviewConsonantGesture != nil {
            previewGesturePoints = [point]
            previewGestureColumnId = gestureAnalyzer.columnId
            onPreviewConsonantGesture?(
                .began(startPoint: point, columnId: previewGestureColumnId),
                [],
                nil
            )
        }
    }

    /// 키별 이동. 롤오버로 먼저 확정한 키와 다른 키가 눌린 뒤의 낡은 키(`isStaleGridKey`)의
    /// 손가락 이동은 버린다 — 새 키의 분석기에 들어가면 새 키가 긴 긋기로 읽힌다.
    func gestureMoved(row: Int, column: Int, to point: CGPoint) {
        guard !isSuperseded(row: row, column: column),
              !isStaleGridKey(row: row, column: column) else { return }
        gestureMoved(to: point)
    }

    /// 입력 확정 없이 진행 중인 긋기를 걷는다 (EarlyTouch 미처리 뗌). 롤오버로 먼저 확정한
    /// 키의 늦은 취소는 새 키의 긋기를 지우면 안 되므로 버린다. 다른 키가 지금 눌려 있으면
    /// (그 사이 상태가 정리돼 이 키가 롤오버 기록에도 없는 경우) 마찬가지로 건드리지 않는다.
    func cancelGesture(row: Int, column: Int) {
        if let i = supersededKeys.firstIndex(where: { $0.row == row && $0.column == column }) {
            supersededKeys.remove(at: i)
            return
        }
        if let active = activeKey, !(active.row == row && active.column == column) { return }
        resetGestureState()
    }

    func gestureMoved(to point: CGPoint) {
        gestureAnalyzer.addPoint(point)
        let directions = gestureAnalyzer.getDirections()
        gestureDirections = directions

        // Update preview vowel based on active key type so preview matches actual output.
        // Vowel primitive keys (ㅣ, ㅡ) use the same resolver as input commit;
        // consonant keys use the 8-direction VowelResolver pattern trie.
        // `gestureStarted` 가 같은 인자로 조회해 둔 값을 쓴다(§ activeKeyContent).
        if let content = activeKeyContent {
            switch content {
            case .vowelPrimitive(let primitive):
                previewVowel = resolveVowelFromPrimitiveDrag(primitive: primitive, directions: directions)
            case .consonant:
                // 자음 키도 대각선 진입(↗↖=ㅣ, ↙↘=ㅡ) 후 파생 모음을 실시간으로
                // 미리 보여준다. 실제 입력(handleKoreanModeGesture)과 동일하게
                // resolveConsonantDiagonalVowel 을 먼저 시도하고, 아니면 trie peek.
                previewVowel = resolveConsonantDiagonalVowel(directions)
                    ?? vowelResolver.peekVowel(
                        directions: directions,
                        firstStrokeCardinal: gestureAnalyzer.currentFirstStrokeCardinal())
            default:
                previewVowel = nil
            }
        } else {
            previewVowel = vowelResolver.peekVowel(
                directions: directions,
                firstStrokeCardinal: gestureAnalyzer.currentFirstStrokeCardinal())
        }
        if onPreviewConsonantGesture != nil {
            previewGesturePoints.append(point)
            onPreviewConsonantGesture?(
                .moved(currentPoint: point,
                       points: previewGesturePoints,
                       columnId: previewGestureColumnId),
                directions,
                previewVowel
            )
        }
    }

    func gestureEnded(row: Int, column: Int) {
        // 롤오버로 이미 확정한 키의 실제 뗌 — 두 번 입력하지 않는다.
        if let i = supersededKeys.firstIndex(where: { $0.row == row && $0.column == column }) {
            supersededKeys.remove(at: i)
            return
        }
        // 다른 그리드 키가 눌린 뒤의 낡은 뗌 — 아래 억제 플래그는 그 새 키의 것이므로 **그보다 먼저**
        // 걸러야 한다. 롱키 타이머를 거절당한 키 뷰는 일반 제스처로 남아 뗌이 여기로 온다.
        if isStaleGridKey(row: row, column: column) { return }
        if didHandleLongPressNumberInCurrentGesture {
            didHandleLongPressNumberInCurrentGesture = false
            resetGestureState()
            return
        }
        if didHandleShiftLongPressInCurrentGesture {
            didHandleShiftLongPressInCurrentGesture = false
            resetGestureState()
            return
        }

        // In preview mode, only the slot B vowel key produces output (via its
        // own dedicated gesture pipeline). All consonant / symbol / backspace
        // taps from KeyGridView are dropped so the preview cannot mutate any
        // composer state or insert into a host text field.
        if previewMode {
            // Still consume any gesture-analyzer state so the next press starts clean.
            let (directions, firstStrokeCardinal) = gestureAnalyzer.finalizeGestureDetailed()
            // Surface the final resolved vowel so the gesture test screen
            // shows what the production keyboard would have committed.
            if onPreviewConsonantGesture != nil {
                let resolved = resolvedPreviewVowel(row: row, column: column, directions: directions,
                                                    firstStrokeCardinal: firstStrokeCardinal)
                onPreviewConsonantGesture?(
                    .ended(points: previewGesturePoints,
                           columnId: previewGestureColumnId),
                    directions,
                    resolved
                )
            }
            previewGesturePoints.removeAll()
            resetGestureState()
            return
        }

        // Production-input + observation path: when the callback is set but
        // previewMode is off (live keyboard inside GestureTestView), peek the
        // analyzer state and emit `.ended` BEFORE handing off to the normal
        // input handlers. We must not finalize/reset the analyzer here — the
        // mode-specific handlers below call `finalizeGesture()` themselves.
        if onPreviewConsonantGesture != nil {
            // finalizeGesture() 로 정리된 directions 를 써서 시각화 "최종 결과"가
            // 실제 입력 경로(handleKoreanModeGesture)와 정확히 일치하게 한다.
            // finalizeGesture 는 상태를 바꾸지 않으므로 아래 핸들러가 다시 호출해도 무방.
            let (directions, firstStrokeCardinal) = gestureAnalyzer.finalizeGestureDetailed()
            let resolved = resolvedPreviewVowel(row: row, column: column, directions: directions,
                                                firstStrokeCardinal: firstStrokeCardinal)
            onPreviewConsonantGesture?(
                .ended(points: previewGesturePoints,
                       columnId: previewGestureColumnId),
                directions,
                resolved
            )
            previewGesturePoints.removeAll()
        }

        switch keyboardMode {
        case .symbolFromKorean, .symbolFromEnglish:
            handleSymbolModeTap(row: row, column: column)
        case .english:
            handleEnglishModeTap(row: row, column: column)
        case .korean:
            handleKoreanModeGesture(row: row, column: column)
        }

        resetGestureState()
    }

    private func handleSymbolModeTap(row: Int, column: Int) {
        guard let content = KeyboardMetrics.keyContent(at: row, column: column, mode: keyboardMode, layout: KeyboardSettings.shared.layoutCustomization, symbolPage: symbolPage) else { return }

        switch content {
        case .symbol(let symbol):
            inputSymbol(symbol)
            returnToLettersAfterBracketIfNeeded(symbol)
        case .backspace:
            deleteBackward()
        default:
            break
        }
    }

    private static let bracketCharacters = Set(bracketPairs.keys).union(bracketPairs.values)

    /// 괄호를 탭한 뒤 원래 글자 자판으로 (설정 `returnToLettersAfterBracket`). 탭 처리 중이라
    /// `toggleSymbolMode()` 를 부르지 않는다 — 그 안의 `supersedeHeldGridKey()` 가 지금 떼는 키를 한 번 더 확정한다.
    private func returnToLettersAfterBracketIfNeeded(_ symbol: String) {
        guard keyboardMode.isSymbol, Self.bracketCharacters.contains(symbol) else { return }
        let enabled = KeyboardSettings.shared.returnToLettersAfterBracket
        let before = keyboardMode
        if enabled {
            symbolPage = 0
            keyboardMode = keyboardMode.toggleSymbol()
        }
        if !previewMode {
            KeyboardSettings.shared.recordBracketReturnDiagnostic(
                "괄호 \(symbol) · 설정 \(enabled ? "ON" : "OFF") · \(String(describing: before)) → \(String(describing: keyboardMode))")
        }
    }

    private func handleEnglishModeTap(row: Int, column: Int) {
        guard let content = KeyboardMetrics.keyContent(at: row, column: column, mode: .english) else { return }

        switch content {
        case .symbol(let symbol):
            inputSymbol(symbol)
        case .backspace:
            deleteBackward()
        case .functional(let kind):
            switch kind {
            case .shift: toggleShift()
            default: break
            }
        default:
            break
        }
    }

    private func handleKoreanModeGesture(row: Int, column: Int) {
        // 옵트인 실측 로그용 원시 획(트림 전) — finalize 는 상태를 바꾸지 않으므로
        // 호출 순서와 무관하게 유효하다. 로깅이 꺼져 있으면 비용 0 에 가깝게.
        let debugLogEnabled = KeyboardSettings.shared.gestureDebugLogEnabled
        let debugRawStrokes = debugLogEnabled ? gestureAnalyzer.currentStrokeInfos() : []
        let debugFinalStrokes = debugLogEnabled ? gestureAnalyzer.finalizedStrokeInfos() : []

        func debugLog(keyLabel: String, result: String) {
            guard debugLogEnabled, !debugRawStrokes.isEmpty else { return }
            GestureDebugLog.append(keyLabel: keyLabel,
                                   raw: debugRawStrokes,
                                   finalized: debugFinalStrokes,
                                   keyWidth: gestureAnalyzer.keyWidth,
                                   result: result)
            typoMarkPending = true
        }

        let (directions, firstStrokeCardinal) = gestureAnalyzer.finalizeGestureDetailed()

        guard let content = KeyboardMetrics.keyContent(at: row, column: column, mode: .korean, layout: KeyboardSettings.shared.layoutCustomization) else { return }

        switch content {
        case .consonant(let consonant):
            if directions.isEmpty {
                // No gesture - treat as tap
                inputConsonant(consonant)
            } else {
                // Gesture completed - input consonant + vowel
                inputConsonant(consonant)

                let vowel = resolveConsonantDiagonalVowel(directions)
                    ?? vowelResolver.resolve(directions: directions,
                                             firstStrokeCardinal: firstStrokeCardinal).vowel
                if let vowel {
                    inputVowel(vowel)
                }
                debugLog(keyLabel: String(describing: consonant),
                         result: vowel.map { String($0.compatibilityCharacter) } ?? "(무효)")
            }

        case .symbol(let symbol):
            inputSymbol(symbol)

        case .backspace:
            deleteBackward()

        case .vowelPrimitive(let primitive):
            if directions.isEmpty {
                inputVowelPrimitive(primitive)
            } else {
                if let vowel = resolveVowelFromPrimitiveDrag(primitive: primitive, directions: directions) {
                    inputVowel(vowel)
                    debugLog(keyLabel: String(describing: primitive),
                             result: String(vowel.compatibilityCharacter))
                } else {
                    inputVowelPrimitive(primitive)
                    debugLog(keyLabel: String(describing: primitive), result: "(폴백 탭)")
                }
            }

        default:
            break
        }
    }

    // MARK: - Public State Reset (for external text field changes)

    func resetComposer() {
        // Reset composer state when text field changes externally
        // (e.g., when user sends a message and the app clears the field)
        stopBackspaceRepeat()
        lastComposingText = ""
        composer.reset()
    }

    /// Resets gesture tracking state only. Intentionally does NOT reset composer
    /// or lastComposingText to preserve in-progress Hangul composition.
    func resetGestureState() {
        stopBackspaceRepeat()
        didHandleLongPressNumberInCurrentGesture = false
        didHandleShiftLongPressInCurrentGesture = false
        dismissPopup()
        activeKey = nil
        activeKeyContent = nil
        activeKeyMode = nil
        gestureStartPoint = nil
        gestureDirections = []
        previewVowel = nil
        gestureAnalyzer.reset()
        // Reload abbreviation store in case user changed settings
        reloadAbbreviationEngine()
    }

    // MARK: - Private Helpers

    /// Map a drag direction on a vowel primitive key to a Jungseong.
    /// Diagonal directions are normalised to the nearest cardinal before lookup.
    /// First stroke produces the base vowel (PR G6); subsequent strokes fold
    /// into compound vowels (PR G14 — ㅘ ㅙ ㅚ ㅝ ㅞ ㅟ ㅔ ㅐ ㅖ ㅒ).
    /// Returns nil if the primitive has no mapping (e.g. .dot).
    /// 긋기 테스트 캔버스 미리보기용 vowel — 키 타입에 맞게 계산.
    /// vowelPrimitive(ㅣ/ㅡ) 키는 실제 입력과 같은 resolveVowelFromPrimitiveDrag,
    /// 자음 키는 8방향 VowelResolver. 통일 안 하면 캔버스가 ㅡ키 ← 를 ㅛ 가 아닌
    /// ㅓ(자음 매핑)로 잘못 표시한다(실제 입력은 ㅛ 인데 미리보기만 ㅓ).
    private func resolvedPreviewVowel(row: Int, column: Int, directions: [GestureDirection],
                                      firstStrokeCardinal: GestureDirection? = nil) -> Jungseong? {
        if let content = KeyboardMetrics.keyContent(at: row, column: column, mode: keyboardMode, layout: KeyboardSettings.shared.layoutCustomization, symbolPage: symbolPage),
           case .vowelPrimitive(let primitive) = content {
            return resolveVowelFromPrimitiveDrag(primitive: primitive, directions: directions)
        }
        return resolveConsonantDiagonalVowel(directions)
            ?? vowelResolver.resolve(directions: directions,
                                     firstStrokeCardinal: firstStrokeCardinal).vowel
    }

    func resolveVowelFromPrimitiveDrag(primitive: VowelPrimitiveType, directions: [GestureDirection]) -> Jungseong? {
        guard let first = directions.first else { return nil }

        // First stroke: base vowel
        let cardinal1 = normalizedCardinal(first)
        guard var current = baseVowelFor(primitive: primitive, direction: cardinal1) else {
            return nil
        }

        // Additional strokes: fold into compound vowels.
        // applySecondaryStroke == nil → keep prior vowel (ignore noise).
        let path = KeyboardSettings.shared.gestureSettings.compoundVowelPath
        for direction in directions.dropFirst() {
            let cardinal = normalizedCardinal(direction)
            if let combined = applySecondaryStroke(current, primitive: primitive, direction: cardinal, path: path) {
                current = combined
            }
        }
        return current
    }

    /// 자음 키에서 첫 획이 대각선이면 ㅣ/ㅡ 진입으로 보고, 후속 방향을 전용
    /// ㅣ/ㅡ 키와 동일한 천지인 파생 규칙으로 해석한다(↗↖=ㅣ, ↙↘=ㅡ).
    /// ㅡ 진입 후 ㅣ방향(↗/↖) 후속은 ㅢ. 첫 획이 카디널이거나 후속 없는 단독
    /// 대각선이면 nil → 호출부가 기존 `VowelResolver`(ㅣ/ㅡ 단독)로 폴백한다.
    func resolveConsonantDiagonalVowel(_ directions: [GestureDirection]) -> Jungseong? {
        // 순정 모아키(기본값)에서는 이 경로 자체가 없다. 대각선은 최종 결과
        // (↖↗=ㅣ, ↙↘=ㅡ)이며, 복합모음은 카디널 조합(ㅘ=↑→ 등)으로만 만든다.
        // nil 을 돌려주면 호출부 3곳이 모두 `VowelResolver` 트라이로 폴백하는데,
        // 그 패턴 테이블(`VowelPattern.patternTrie`, 공통 + 직각)이 이미 순정 스펙과 동일하다.
        // 단독 대각선은 어차피 아래 `rest.isEmpty` 가드로 폴백하므로, 이 게이트는
        // 클래식/확장형 레이아웃의 ㅣ/ㅡ 입력에 영향을 주지 않는다.
        guard KeyboardSettings.shared.consonantDiagonalDerivationEnabled else { return nil }
        guard let first = directions.first, first.isDiagonal else { return nil }
        let primitive: VowelPrimitiveType = (first == .upRight || first == .upLeft) ? .bar : .dash
        let rest = Array(directions.dropFirst())
        guard !rest.isEmpty else { return nil }   // 단독 대각선(ㅣ/ㅡ)은 기존 경로에 맡김
        // ㅡ + ㅣ방향(대각선 후속) = ㅢ (전용키 로직엔 없어 여기서 보강)
        if primitive == .dash, rest.contains(where: { $0 == .upLeft || $0 == .upRight }) {
            return .ㅢ
        }
        return resolveVowelFromPrimitiveDrag(primitive: primitive, directions: rest)
    }

    private func normalizedCardinal(_ direction: GestureDirection) -> GestureDirection {
        switch direction {
        case .upLeft, .upRight:     return .up
        case .downLeft, .downRight: return .down
        default:                    return direction
        }
    }

    private func baseVowelFor(primitive: VowelPrimitiveType, direction: GestureDirection) -> Jungseong? {
        switch primitive {
        case .bar:   // ㅣ key: ←ㅓ →ㅏ ↑ㅕ ↓ㅑ
            switch direction {
            case .left:  return .ㅓ
            case .right: return .ㅏ
            case .up:    return .ㅕ
            case .down:  return .ㅑ
            default:     return nil
            }
        case .dash:  // ㅡ key: ↑ㅗ ↓ㅜ ←ㅛ →ㅠ
            switch direction {
            case .up:    return .ㅗ
            case .down:  return .ㅜ
            case .left:  return .ㅛ
            case .right: return .ㅠ
            default:     return nil
            }
        case .dot:   // ㆍ key: no drag mapping
            return nil
        }
    }

    /// Fold an additional stroke into the running vowel.
    /// Returns nil if the stroke doesn't produce a known compound — caller
    /// then keeps the previous vowel intact.
    private func applySecondaryStroke(_ current: Jungseong, primitive: VowelPrimitiveType, direction: GestureDirection,
                                      path: CompoundVowelPath) -> Jungseong? {
        switch primitive {
        case .dash:
            // 세로 왕복 전용(이슈 #29): ㅡ 키에서도 직각 ↑→=ㅘ / ↓←=ㅝ 를 끈다.
            // ㅡ 키는 원래 ↑↓→ 가 ㅚ 에서 멈추므로(ㅚ+→ 간선 없음), 이 모드에서만
            // ㅚ+→=ㅘ / ㅟ+←=ㅝ 체인을 열어 ㅘ·ㅝ 에 도달할 길을 남긴다. 기본
            // 모드의 표는 그대로 — 기존 사용자의 ㅡ 키 동작이 달라지면 안 된다.
            if path == .verticalOnly {
                switch (current, direction) {
                case (.ㅗ, .right): return nil
                case (.ㅜ, .left):  return nil
                case (.ㅚ, .right): return .ㅘ
                case (.ㅟ, .left):  return .ㅝ
                default: break
                }
            }
            switch (current, direction) {
            // ㅗ → ㅘ (→) / ㅚ (←,↓ 역방향)
            case (.ㅗ, .right): return .ㅘ
            case (.ㅗ, .left):  return .ㅚ
            case (.ㅗ, .down):  return .ㅚ
            // ㅘ → ㅙ (어느 방향이든 추가 stroke로 ㅣ 합성)
            case (.ㅘ, .left):  return .ㅙ
            case (.ㅘ, .right): return .ㅙ
            case (.ㅘ, .up):    return .ㅙ
            case (.ㅘ, .down):  return .ㅙ
            // ㅜ → ㅝ (←) / ㅟ (→,↑ 역방향)
            case (.ㅜ, .left):  return .ㅝ
            case (.ㅜ, .right): return .ㅟ
            case (.ㅜ, .up):    return .ㅟ
            // ㅝ → ㅞ (어느 방향이든 추가 stroke로 ㅣ 합성)
            case (.ㅝ, .left):  return .ㅞ
            case (.ㅝ, .right): return .ㅞ
            case (.ㅝ, .up):    return .ㅞ
            case (.ㅝ, .down):  return .ㅞ
            // 천지인 멀티스트로크: ㅗ→ㅚ→ㅛ (↑↓↑), ㅜ→ㅟ→ㅠ (↓↑↓)
            case (.ㅚ, .up):    return .ㅛ
            case (.ㅟ, .down):  return .ㅠ
            default: return nil
            }
        case .bar:
            switch (current, direction) {
            // ㅓ → ㅔ (→ 또는 수직 perpendicular stroke로 ㅣ 추가)
            case (.ㅓ, .right): return .ㅔ
            case (.ㅓ, .up):    return .ㅔ
            case (.ㅓ, .down):  return .ㅔ
            // ㅏ → ㅐ (← 또는 수직 perpendicular stroke로 ㅣ 추가)
            case (.ㅏ, .left):  return .ㅐ
            case (.ㅏ, .up):    return .ㅐ
            case (.ㅏ, .down):  return .ㅐ
            // ㅕ → ㅖ (수평 ←/→ 또는 ↓ 역방향)
            case (.ㅕ, .right): return .ㅖ
            case (.ㅕ, .left):  return .ㅖ
            case (.ㅕ, .down):  return .ㅖ
            // ㅑ → ㅒ (수평 ←/→ 또는 ↑ 역방향)
            case (.ㅑ, .right): return .ㅒ
            case (.ㅑ, .left):  return .ㅒ
            case (.ㅑ, .up):    return .ㅒ
            // 천지인 멀티스트로크: ㅓ→ㅔ→ㅕ (←→←), ㅏ→ㅐ→ㅑ (→←→)
            case (.ㅔ, .left):  return .ㅕ
            case (.ㅐ, .right): return .ㅑ
            default: return nil
            }
        case .dot:
            return nil
        }
    }

    private func handleComposerAction(_ action: HangulComposer.ComposerAction) {
        switch action {
        case .none:
            break
        case .update:
            updateComposingText()
        case .commit, .commitAndUpdate, .commitAndCommit:
            var committed = composer.flushCommittedText()
            // 화면을 지우기 전에 판정해야 앞 글자를 읽을 수 있다.
            let typoFix = doubleFinalTypoFix(for: committed)

            // 1. First, delete the composing text currently on screen
            for _ in lastComposingText {
                delegate?.deleteBackward()
            }
            lastComposingText = ""

            if let typoFix {
                delegate?.deleteBackward()
                abbreviationEngine.dropLastFromBuffer()
                committed = typoFix
            }

            // 2. Insert the committed text
            if !committed.isEmpty {
                delegate?.insertText(committed)
                abbreviationEngine.processComposedText(committed)
            }

            // 3. Update with the new composing character (if any)
            updateComposingText()
        case .delete:
            // If there's composing text, delete it; otherwise pass through to delegate
            if !lastComposingText.isEmpty {
                // Clear the composing text from screen
                for _ in lastComposingText {
                    delegate?.deleteBackward()
                }
                lastComposingText = ""
            } else {
                delegate?.deleteBackward()
            }
            updateComposingText()
        }
    }

    private func updateComposingText() {
        // composingDisplay returns the full multi-character string for
        // dotPending states (e.g. "ㅇㆍㆍ"). Single-character states still
        // return one Character's worth of text.
        let composing = composer.composingDisplay
        let previous = lastComposingText
        lastComposingText = composing
        delegate?.updateComposingText(from: previous, to: composing)
    }

    /// 조합 글자 `second` 가 확정될 때 그 앞 글자와 합쳐 겹받침 오타면 대신할 글자. 호스트 문맥이 없으면 nil.
    private func doubleFinalTypoFix(for second: String) -> String? {
        guard KeyboardSettings.shared.doubleFinalTypoFixEnabled, !lastComposingText.isEmpty,
              delegate?.hostHasSelection() != true,   // 선택이 있으면 첫 삭제가 선택을 지운다
              let before = delegate?.textBeforeCursor(), before.hasSuffix(lastComposingText),
              let first = before.dropLast(lastComposingText.count).last else { return nil }
        return HangulConstants.doubleFinalTypos[String(first) + second]
    }

    /// - Parameter fixingTypo: 사용자가 글자를 끝낸 입력에서만 `true`. 커서 이동·후보 선택은
    ///   화면을 고치지 않아야 하거나 지울 글자 수를 먼저 세어 두므로 `false`.
    private func commitCurrent(fixingTypo: Bool = false) {
        if fixingTypo, let typoFix = doubleFinalTypoFix(for: lastComposingText) {
            for _ in 0...lastComposingText.count { delegate?.deleteBackward() }
            delegate?.insertText(typoFix)
            abbreviationEngine.dropLastFromBuffer()
            lastComposingText = typoFix
        }
        // The composing character is already on screen, so just reset state
        // without inserting it again.
        // Feed the current composing text to abbreviation engine before resetting.
        if !lastComposingText.isEmpty {
            abbreviationEngine.processComposedText(lastComposingText)
        }
        lastComposingText = ""
        composer.reset()
    }

    private func commitAndInsert(_ text: String) {
        commitCurrent()
        delegate?.insertText(text)
    }

    /// 키를 **누르는 순간** 울리는 피드백 (이슈 #23).
    ///
    /// 모아+ 는 긋기 키보드라 손가락이 붙어 있는 시간이 길다. 입력이 확정되는 시점
    /// (= 손을 뗄 때)에 울리면 획을 긋는 내내 아무 반응이 없다가 마지막에 한 번
    /// 울려서 "반응이 늦다" 로 느껴진다. iOS 기본 키보드와 마찬가지로 누르는 순간
    /// 울리고, 획이 끝날 때는 다시 울리지 않는다 (키 하나에 진동 하나).
    ///
    /// 백스페이스는 예외적으로 `deleteBackward()` 안에 남겨 뒀다 — 누른 즉시 한 번
    /// 지우고 자동 반복으로 이어지는 구조라, 반복 틱마다 울려야 하기 때문이다.
    func keyPressFeedback(_ key: ClickKey = .key) {
        if previewMode { return }
        delegate?.triggerKeyFeedback(key)
    }

    /// 레이어 전환 키(한/영 · 123/한글 · 심볼 페이지 #+=/123)를 **누르는 순간**의 피드백 (이슈 #41).
    /// 이 키들은 탭 햅틱 **대신** 레이어 전환 햅틱을 낸다(설정 "레이어 전환" — 꺼져 있으면 진동
    /// 없음). 기능행 키가 환경 값 `layerSwitchPressFeedback` 으로 부른다 — `keyPressFeedback()` 과
    /// 같은 자리(누름 시점, 키 하나에 한 번)이고, 입력 메서드(`toggleLetterMode` 등)는 울리지 않는다.
    func layerSwitchPressFeedback() {
        if previewMode { return }
        delegate?.triggerLayerSwitchFeedback()
    }

    private func startBackspaceRepeat() {
        backspaceDeleteCount = 0
        backspaceInitialDelayTimer?.invalidate()
        backspaceInitialDelayTimer = makeTimer(interval: backspaceRepeatInitialDelay, repeats: false) { [weak self] _ in
            guard let self, self.isBackspacePressing else { return }

            // Phase 1: character-by-character delete
            let repeatInterval = KeyboardSettings.shared.backspaceRepeatInterval
            self.backspaceRepeatTimer?.invalidate()
            self.backspaceRepeatTimer = self.makeTimer(interval: repeatInterval, repeats: true) { [weak self] _ in
                guard let self, self.isBackspacePressing else { return }
                self.backspaceDeleteCount += 1
                self.deleteBackward()
            }

            // Phase 2: switch to word-level delete (if enabled)
            if KeyboardSettings.shared.wordDeleteEnabled {
                let accelDelay = KeyboardSettings.shared.wordDeleteDelay
                self.backspaceAccelTimer?.invalidate()
                self.backspaceAccelTimer = self.makeTimer(interval: accelDelay, repeats: false) { [weak self] _ in
                    guard let self, self.isBackspacePressing else { return }
                    self.backspaceRepeatTimer?.invalidate()
                    self.backspaceRepeatTimer = self.makeTimer(interval: KeyboardMetrics.wordDeleteRepeatInterval, repeats: true) { [weak self] _ in
                        guard let self, self.isBackspacePressing else { return }
                        self.deleteWord()
                    }
                }
            }
        }
    }

    /// Delete one word (characters until previous space or line break)
    private func deleteWord() {
        // The runtime delegate is always `KeyboardViewController`; this
        // cast only fails in a unit-test stub. Tests don't exercise word
        // delete, so silently no-op rather than guess at character counts.
        guard let vc = delegate as? KeyboardViewController else { return }
        let before = vc.textDocumentProxy.documentContextBeforeInput ?? ""
        if before.isEmpty { return }

        // Find the last word boundary (space, newline, or punctuation)
        let trimmed = before.hasSuffix(" ") ? String(before.dropLast()) : before
        if let lastSpace = trimmed.lastIndex(where: { $0 == " " || $0 == "\n" }) {
            let charsToDelete = trimmed.distance(from: lastSpace, to: trimmed.endIndex)
            let total = before.count - (before.count - charsToDelete - (before.hasSuffix(" ") ? 1 : 0))
            for _ in 0..<max(total, 1) { delegate?.deleteBackward() }
        } else {
            // No space found — delete entire remaining text
            for _ in 0..<before.count { delegate?.deleteBackward() }
        }
    }

    private func stopBackspaceRepeat() {
        isBackspacePressing = false
        backspaceDeleteCount = 0
        backspaceInitialDelayTimer?.invalidate()
        backspaceInitialDelayTimer = nil
        backspaceRepeatTimer?.invalidate()
        backspaceRepeatTimer = nil
        backspaceAccelTimer?.invalidate()
        backspaceAccelTimer = nil
    }

    private func makeTimer(interval: TimeInterval, repeats: Bool, handler: @escaping (Timer) -> Void) -> Timer {
        let timer = Timer(timeInterval: interval, repeats: repeats, block: handler)
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }
}

protocol KeyboardViewModelDelegate: AnyObject {
    func insertText(_ text: String)
    func deleteBackward()
    func updateComposingText(from previous: String, to current: String)
    func switchToNextKeyboard()
    /// 키보드 내림 키 (이슈 #51). `dismissKeyboard()` 와 이름을 달리 둔다 — 같으면 컨트롤러가 물려받은
    /// `UIInputViewController.dismissKeyboard()` 와 확장 기본값 중 무엇이 불릴지 읽는 사람이 헷갈린다.
    func hideKeyboard()
    /// 키를 누른 순간의 탭 피드백(탭 햅틱 + 클릭 사운드).
    func triggerHapticFeedback()
    func triggerKeyFeedback(_ key: ClickKey)
    /// 레이어 전환 키를 누른 순간 — 탭 햅틱 대신 레이어 전환 햅틱 + 클릭 사운드 (이슈 #41).
    /// 프로토콜 요구사항으로 둬야 컨트롤러 구현이 동적으로 불린다(확장 기본값만 있으면 정적 디스패치로
    /// 기본값이 불린다). 기본값은 아무것도 하지 않는다 — 테스트 스텁·호스트 앱 미리보기용.
    func triggerLayerSwitchFeedback()
    /// 롱키 팝업이 실제로 열린 순간 (이슈 #41). 기본값은 아무것도 하지 않는다.
    func triggerLongPressFeedback()
    func moveCursor(by offset: Int)
    /// Text immediately before the caret, used for context-aware input
    /// automation (double-space → period). Returns nil when the host
    /// context is unavailable.
    func textBeforeCursor() -> String?
    /// Text immediately after the caret. Used together with
    /// `textBeforeCursor()` to tell "caret at field start" (before nil,
    /// after non-nil) apart from "host reports no context at all"
    /// (both nil) in `freezeComposerIfCaretMoved`.
    func textAfterCursor() -> String?
    /// Whether this host field is one where capitalizing is plainly wrong
    /// (email, URL, numeric). Judged from the **keyboard type**, not from
    /// `autocapitalizationType` — 실기기 실측 2026-09-02: 평범한 빈 입력창에서도
    /// 프록시가 `.none` 을 돌려줘(진단 `allows=false`) 자동 대문자가 영영 안 켜졌다.
    /// 키보드 타입은 서드파티 키보드가 숫자 패드를 띄우는 근거라 신뢰할 수 있다.
    /// Defaults to true when the host says nothing.
    func hostAllowsAutoCapitalization() -> Bool
    /// 진단 기록용 원시 트레이트 값. 판정에는 쓰지 않는다.
    func hostInputTraitsDebugInfo() -> String

    /// Whether the host document contains any text at all. Distinguishes an
    /// empty field (no context because there is nothing) from a secure field
    /// (text exists, context withheld).
    func hostHasText() -> Bool

    /// 호스트 입력란에 선택 영역이 있는가. 단어 추천은 이때 동작하지 않는다 — 첫 `deleteBackward` 가 선택을
    /// 지워 버려 글자 수 계산이 어긋난다. 프로토콜 본문에 둬야 컨트롤러 구현이 동적으로 불린다.
    func hostHasSelection() -> Bool
}

extension KeyboardViewModelDelegate {
    func triggerKeyFeedback(_ key: ClickKey) { triggerHapticFeedback() }
    func hostHasSelection() -> Bool { false }
    func hideKeyboard() {}
    func triggerLayerSwitchFeedback() {}
    func triggerLongPressFeedback() {}
    func textBeforeCursor() -> String? { nil }
    func textAfterCursor() -> String? { nil }
    func hostAllowsAutoCapitalization() -> Bool { true }
    func hostHasText() -> Bool { true }
    func hostInputTraitsDebugInfo() -> String { "-" }
}

// MARK: - AbbreviationEngineDelegate

extension KeyboardViewModel: AbbreviationEngineDelegate {
    @discardableResult
    func abbreviationEngine(_ engine: AbbreviationEngine, shouldReplace trigger: String, with replacement: String, delimiter: Character) -> Bool {
        // Suggestion-mode candidates are confirmed *after* the user typed
        // the delimiter, which by then was already inserted into the proxy
        // (`inputSpace`/`inputReturn` only suppresses insertion when the
        // engine immediately replaces — `.onDelimiter` mode). Strip that
        // trailing delimiter first so the deletion arithmetic matches both
        // confirmation paths. `.onDelimiter` confirmations skipped the
        // insertText, so this branch is a no-op there.
        // NOTE: read the host context through `delegate?.textBeforeCursor()`, not
        // `delegate as? KeyboardViewController`. On device the two are identical
        // (KeyboardViewController.textBeforeCursor() returns
        // documentContextBeforeInput verbatim), but the cast made this guard —
        // and the second-pass guard below — dead code in every unit test, so the
        // deletion arithmetic shipped unexercised.
        //
        // Before deleting anything, make sure the screen actually ends with the
        // trigger. The engine's buffer and the host text can drift apart —
        // `processBackspace()` shrinks the buffer by one while the composer may
        // eat a composing glyph instead, so the buffer can end up a *subsequence*
        // of what is on screen. Deleting `trigger.count` characters blind in that
        // state eats user text. When the host gives us no context at all (secure
        // fields, test stubs) we have no evidence either way and proceed as before.
        let hostContext = delegate?.textBeforeCursor()
        if let before = hostContext,
           !before.hasSuffix(trigger),
           !before.hasSuffix(trigger + String(delimiter)) {
            // Screen and buffer disagree — skip the replacement rather than
            // corrupt the user's text. The delimiter the user typed stays put.
            return false
        }
        if let before = hostContext,
           before.hasSuffix(trigger + String(delimiter)) {
            delegate?.deleteBackward()
        }
        // Delete trigger text from screen.
        // Each character was individually committed by the Hangul composer,
        // so we delete one-by-one. However, the last character may have been
        // left as composing text (not re-inserted via insertText), so we
        // delete trigger.count times plus account for any residual composing state.
        // To be safe, delete enough times and verify via documentContextBeforeInput.
        var remaining = trigger.count
        while remaining > 0 {
            delegate?.deleteBackward()
            remaining -= 1
        }
        // Composer state can leave the last character of the trigger uncommitted
        // when the engine fires; in that case the first `trigger.count` deletes
        // remove `trigger.count - 1` real characters and one composing char that
        // was already going to be replaced. If the *entire* trigger is still
        // visible after the first pass, do a second `trigger.count` pass — but
        // never more than that, and never on a partial suffix. Deleting partial
        // suffixes risked eating user-typed characters that happened to share a
        // prefix with the trigger.
        if let before = delegate?.textBeforeCursor(),
           before.hasSuffix(trigger) {
            for _ in 0..<trigger.count {
                delegate?.deleteBackward()
            }
        }
        // Insert the replacement, and the confirming delimiter unless the user
        // asked us to swallow it (space only — see shouldKeepConfirmDelimiter).
        let keepsDelimiter = shouldKeepConfirmDelimiter(delimiter)
        lastExpansionKeptDelimiter = keepsDelimiter
        delegate?.insertText(keepsDelimiter ? replacement + String(delimiter) : replacement)
        HapticManager.shared.playAbbreviationConfirm()
        return true
    }

    /// 확정 구분자를 결과 뒤에 남길지.
    ///
    /// 설정 대상은 **스페이스뿐**이다. 기호(`.` `,` `!` …)는 사용자가 의도해서 찍은
    /// 문장부호이고 엔터는 줄바꿈/전송이라, 빼면 입력을 삼키는 것이 된다.
    private func shouldKeepConfirmDelimiter(_ delimiter: Character) -> Bool {
        guard delimiter == " " else { return true }
        return KeyboardSettings.shared.abbreviationKeepConfirmSpaceEnabled
    }

    func abbreviationEngine(_ engine: AbbreviationEngine, showCandidateFor expansion: ShortcutExpansion) {
        abbreviationCandidate = expansion
        abbreviationCandidates = [expansion]
        isAbbreviationCandidateVisible = true
    }

    func abbreviationEngine(_ engine: AbbreviationEngine, showCandidatesFor expansions: [ShortcutExpansion]) {
        // 빈 후보로 바를 띄우지 않는다 — 뷰와 컨트롤러(높이 보정)가 이 플래그 하나만
        // 보므로, 내용 없는 바가 떠서 높이만 늘어나는 상태가 생기면 안 된다.
        guard !expansions.isEmpty else { return }
        abbreviationCandidates = expansions
        abbreviationCandidate = expansions.first
        isAbbreviationCandidateVisible = true
    }

    func abbreviationEngineDidDismissCandidate(_ engine: AbbreviationEngine) {
        isAbbreviationCandidateVisible = false
        abbreviationCandidate = nil
        abbreviationCandidates = []
    }

    func abbreviationEngine(_ engine: AbbreviationEngine, shouldRestore original: String, removing replacement: String, delimiter: Character) {
        // The expansion inserted `replacement + delimiter` on screen. Restore
        // must remove the delimiter too — deleting only `replacement` leaves
        // the delimiter behind and appends the trigger after it ("♥ㅎㅌ" bug).
        // Unless the confirming space was swallowed, in which case the footprint
        // is the replacement alone — deleting one more would eat a real character.
        let footprint = replacement.count
            + (lastExpansionKeptDelimiter ? String(delimiter).count : 0)
        for _ in 0..<footprint {
            delegate?.deleteBackward()
        }
        // Re-insert the original trigger
        delegate?.insertText(original)
    }
}
