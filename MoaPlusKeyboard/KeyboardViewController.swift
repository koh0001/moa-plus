import UIKit
import SwiftUI
import AudioToolbox
import Combine

class KeyboardViewController: UIInputViewController, UIInputViewAudioFeedback {

    // Required for playInputClick() to work
    var enableInputClicksWhenVisible: Bool { return true }

    private var keyboardView: UIViewController?
    private let viewModel = KeyboardViewModel()
    private var heightConstraint: NSLayoutConstraint?
    /// First viewDidAppear is the cold start — no prior lifecycle to recover
    /// from, so we skip the isUserInteractionEnabled toggle that exists for
    /// recovering touch delivery after background→foreground transitions.
    private var hasAppearedOnce = false
    /// True while our own insert/delete is in flight. Our text edits always
    /// fire textWillChange→textDidChange and incidentally move the selection;
    /// a user tapping elsewhere in the field fires selectionDidChange WITHOUT
    /// a text change. This flag lets selectionDidChange tell the two apart so
    /// only a genuine external caret move clears the composer (the
    /// "안욥하세욥" bug). Cleared on the next runloop tick after textDidChange
    /// because selectionDidChange arrives synchronously within the same edit.
    private var isProgrammaticTextChange = false
    /// Keeps the container height in sync while the keyboard is on screen and
    /// the user drags the height slider in the host app. `viewWillAppear`
    /// already re-applies on every show; this covers the split-screen /
    /// side-by-side case where no re-appearance happens.
    private var heightScaleCancellable: AnyCancellable?
    /// 하단 여백 두 설정(자동 토글 / 추가 여백)에 대한 구독.
    /// `heightScaleCancellable` 과 같은 이유 — 호스트 앱에서 슬라이더를 드래그하는
    /// 동안에도 컨테이너 높이가 따라가야 한다(스플릿 뷰에서는 재등장이 없다).
    private var bottomInsetCancellables: Set<AnyCancellable> = []
    /// 약어 후보 바는 키보드 VStack 안에 끼어들어가므로, 컨테이너 높이를 그만큼
    /// 늘리지 않으면 아래쪽 기능행이 잘린다(실기기 확인). 표시 상태를 여기서 들고 있다가
    /// 모든 높이 계산 지점에 반영한다.
    private var isCandidateBarVisible = false
    private var candidateBarCancellable: AnyCancellable?
    private var keyboardModeCancellable: AnyCancellable?
    private var wordSuggestionRefreshPending = false
    /// 호스트 앱의 백그라운드 ↔ 포그라운드 전환 관찰자.
    ///
    /// 익스텐션에는 `UIApplication` 이 없으므로 `NSExtensionHost*` 알림을 쓴다.
    /// 키보드를 **띄운 채** 앱만 전환하고 돌아오면 뷰가 사라진 적이 없어
    /// `viewDidAppear` 가 불리지 않는다 → 거기 있던 터치 복구 토글도 안 돈다.
    /// 그 결과 키보드가 살아 보이는데 입력이 먹지 않는다(카카오톡 실기기 확인).
    private var hostForegroundObserver: NSObjectProtocol?
    private var hostBackgroundObserver: NSObjectProtocol?

    override func viewDidLoad() {
        super.viewDidLoad()

        // Match the SwiftUI keyboard background fallback color so the first
        // frame doesn't flash the bare UIInputViewController background
        // (system keyboard gray) before SwiftUI's Color(.systemGray6) lays in.
        view.backgroundColor = UIColor.systemGray6

        // 키보드 높이 설정 (iOS 키보드 익스텐션은 명시적 높이 필요)
        guard let rootView = self.view else { return }
        let heightConstraint = NSLayoutConstraint(
            item: rootView,
            attribute: .height,
            relatedBy: .equal,
            toItem: nil,
            attribute: .notAnAttribute,
            multiplier: 1.0,
            constant: computedKeyboardHeight()
        )
        // 999, not .required(1000): on globe-key keyboard switches iOS lays
        // the input container out at its own provisional height first. A
        // .required height constraint then "snaps" in a frame later — the
        // visible jump-then-settle the user reported. 999 lets our height
        // win steady-state while yielding to the system's transient layout,
        // so it converges without the jump/flicker.
        heightConstraint.priority = UILayoutPriority(rawValue: 999)
        rootView.addConstraint(heightConstraint)
        self.heightConstraint = heightConstraint

        viewModel.delegate = self
        // iOS only permits input-mode switching when it says so (e.g. more than
        // one keyboard installed). Feeding it to the view model keeps the globe
        // key from ever rendering as a dead button. Re-applied on every
        // appearance below, since the user can add a keyboard mid-session.
        viewModel.canSwitchInputMode = needsInputModeSwitchKey
        // Settings must be loaded before SwiftUI hosts the keyboard so the
        // first measure pass sees the user's layout/theme — otherwise the
        // initial frame uses defaults and visibly re-renders once
        // viewWillAppear's loadAll() lands.
        KeyboardSettings.shared.loadAll()
        applyAppearanceMode()
        setupKeyboardView()
        observeHeightScale()
        observeBottomInset()
        observeCandidateBar()
        observeHostLifecycle()
        // Audio session warmup removed: it ignored clickSoundEnabled and
        // played an unconditional click on every keyboard show, audible
        // even to users who disabled sounds and inconsistent with normal
        // typing volume. iOS routes the first real AudioServicesPlaySystemSound
        // call fine without explicit warmup.
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // The keyboard extension lives in a separate process from the main
        // app, so @Published mutations there don't notify our singleton.
        // Reload from App Group UserDefaults on every appearance to pick up
        // theme/gesture/etc. changes the user just made in the host app.
        // No forced layoutIfNeeded — letting UIKit/SwiftUI run their normal
        // layout pass once avoids a visible double-layout flicker on first
        // appearance.
        KeyboardSettings.shared.loadAll()
        applyAppearanceMode()
        // 커스텀 클릭음은 세션 활성화(동기)·시스템 사운드 등록을 첫 키 입력 전에 끝내 둔다. 소리는 내지 않는다.
        let sound = KeyboardSettings.shared
        if sound.clickSoundEnabled, sound.customClickSoundEnabled, hasFullAccess {
            ClickSoundPlayer.shared.prepare(sound.customClickSound, volume: sound.clickSoundVolume,
                                            headphonesUseMediaVolume: sound.customClickSoundHeadphonesUseMediaVolume)
        }
        // `viewDidLoad` 시점에는 아직 레이아웃 전이라 `safeAreaInsets.bottom` 이 0 이고,
        // 첫 제약 상수가 여백만큼 짧게 잡힌다. `viewSafeAreaInsetsDidChange` 가
        // 곧바로 키우므로 결과는 같지만 한 번의 정착 과정을 거친다 — 위 999 우선순위
        // 주석이 설명하는 것과 같은 종류의 수렴이다.
        viewModel.bottomSafeAreaInset = view.safeAreaInsets.bottom
        // 추천 줄 자리는 높이를 정하기 **전에** 판정한다 — 비동기 갱신(viewDidAppear)에만 맡기면 키보드가
        // 뜬 뒤 줄만큼 한 번 더 커진다.
        viewModel.updateWordSuggestionBarVisibility()
        heightConstraint?.constant = computedKeyboardHeight()
        viewModel.canSwitchInputMode = needsInputModeSwitchKey
        loadSystemTextReplacementsIfEnabled()
        // 빈 필드로 새로 열렸을 때는 textDidChange 가 아직 한 번도 불리지 않는다.
        viewModel.refreshAutoCapitalization()
    }

    /// iOS 텍스트 대치를 단축어 엔진에 넣는다 (설정 `systemTextReplacementEnabled`). 사용자가 설정 앱에서 목록을
    /// 고쳤을 수 있어 등장할 때마다 다시 받는다. 완료 스레드가 문서에 없어 메인으로 넘긴다.
    private func loadSystemTextReplacementsIfEnabled() {
        guard KeyboardSettings.shared.systemTextReplacementEnabled else {
            KeyboardSettings.shared.recordTextReplacementDiagnostic("키보드가 읽은 설정 OFF")
            return
        }
        // 완료가 오면 개수로 덮어쓴다 — 이 줄이 남아 있으면 완료가 오지 않은 것.
        KeyboardSettings.shared.recordTextReplacementDiagnostic("요청함 (완료 대기)")
        requestSupplementaryLexicon { [weak self] lexicon in
            // UILexicon 은 메인 전용(NS_SWIFT_UI_ACTOR) — 항목도 메인에서 읽는다.
            DispatchQueue.main.async {
                let pairs = lexicon.entries.map { (userInput: $0.userInput, documentText: $0.documentText) }
                self?.viewModel.setSystemTextReplacements(pairs)
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // `viewWillAppear` 시점에는 프록시가 아직 호스트 필드에 붙기 전일 수 있어
        // 문맥이 비어 온다. 등장이 끝난 뒤 한 번 더 판정한다 (멱등).
        viewModel.refreshAutoCapitalization()

        // 전체 접근 허용 상태를 App Group 에 남긴다 (개발자 리포트 판독용). 꺼져 있으면
        // 공유 컨테이너 자체를 못 써 이 기록은 앱에 도달하지 않는다 — 리포트에 "기록
        // 없음" 이 남는 것 자체가 단서다. 켜져 있을 때는 ON 으로 확정된다.
        KeyboardSettings.shared.recordFullAccess(hasFullAccess)

        // Skip the touch-recovery toggle on the very first appearance. It
        // exists to fix touch delivery after background→foreground cycles,
        // and applying it on cold start causes a visible reattach flash.
        if hasAppearedOnce, let hostingView = keyboardView?.view {
            hostingView.isUserInteractionEnabled = false
            hostingView.isUserInteractionEnabled = true
        }
        hasAppearedOnce = true

        // 안전영역 기록/반영은 **여기서도** 해야 한다. `viewSafeAreaInsetsDidChange`
        // 는 값이 *바뀔 때만* 불리므로, 처음부터 0 이고 계속 0 인 환경(iOS 26 처럼
        // 시스템이 키보드 아래에 지구본 바를 직접 그려 우리 뷰가 홈 인디케이터
        // 구역까지 내려가지 않는 경우)에서는 한 번도 호출되지 않는다.
        // 그러면 진단 기록이 영영 비어 있어 "먹었는지 / 이중인지"를 판정할 수 없다.
        publishSafeAreaInset()

        // Reset any stuck gesture state (e.g., user was mid-drag when backgrounding)
        viewModel.resetGestureState()

        // 입력란이 바뀌었을 수 있다 — 추천 바 표시(입력란 종류) 판정 + 언어별 첫 호출 비용을 지금 치른다.
        scheduleWordSuggestionRefresh()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        EarlyTouchDiagnostics.flush(force: true)
        // The keyboard can be torn down mid-press — e.g. the host app presents
        // a photo picker while the finger is still holding backspace. The
        // repeat timer is driven by a Timer, not by touch events, so nothing
        // else stops it: it keeps firing deleteBackward() against the proxy of
        // a field the user can no longer see. Previously this was only cleared
        // on the *next* viewDidAppear, i.e. after the damage was done.
        viewModel.resetGestureState()
    }

    private func computedKeyboardHeight() -> CGFloat {
        let bounds = UIScreen.main.bounds
        let screenShort = min(bounds.width, bounds.height)
        let screenLong = max(bounds.width, bounds.height)
        // 키보드 폭 = 현재 화면 폭. 레이아웃 전이면 UIScreen 폭으로 폴백.
        let width = view.bounds.width > 0 ? view.bounds.width : bounds.width
        let isPad = KeyboardMetrics.usesPadMetrics(
            isPad: traitCollection.userInterfaceIdiom == .pad, keyboardWidth: width)
        let isLandscape = KeyboardMetrics.isLandscapeKeyboard(
            keyboardWidth: width, screenShort: screenShort, screenLong: screenLong)
        return KeyboardMetrics.keyboardHeight(
            isPad: isPad, isLandscape: isLandscape, screenShort: screenShort, screenLong: screenLong,
            scale: KeyboardSettings.shared.keyboardHeightScale)
            + candidateBarExtraHeight
            + bottomInset()
    }

    /// 현재 기기/설정 기준 하단 여백.
    ///
    /// 자동 여백의 근거는 **실측 `view.safeAreaInsets.bottom` 뿐**이고 기기 추정에
    /// 기대지 않는다. 이 값은 정의상 "이 뷰 하단에서 시스템 UI(홈 인디케이터)에
    /// 가려지는 영역"이므로, iOS 가 0 을 보고하면 우리 뷰는 애초에 그 구역까지
    /// 내려가 있지 않다는 뜻이다 — 홈 버튼 기기든, 시스템이 이미 띄워 준
    /// 경우든 여백을 더하면 그만큼 헛돈다. **화면 크기로 34pt 를 추정해 더하는
    /// 폴백을 넣지 말 것**: 여백이 이중으로 들어가는 유일한 경로다.
    ///
    /// `KeyboardView` 도 **같은 규칙**으로 계산해야 한다 — 컨테이너 높이와
    /// 그리드 배분이 어긋나면 기능행이 잘린다.
    private func bottomInset() -> CGFloat {
        KeyboardMetrics.resolvedBottomInset(
            autoEnabled: KeyboardSettings.shared.keyboardAutoBottomInsetEnabled,
            deviceInset: view.safeAreaInsets.bottom,
            extra: KeyboardSettings.shared.keyboardExtraBottomInset)
    }

    /// 익스텐션에서만 읽히는 실측 안전영역을 뷰 모델로 넘긴다(글로브 키의
    /// `canSwitchInputMode` 와 같은 경로). SwiftUI 쪽 여백 계산이 이 값을 본다.
    private func publishSafeAreaInset() {
        let measured = view.safeAreaInsets.bottom
        recordGeometryDiagnostic(measured: measured)
        guard viewModel.bottomSafeAreaInset != measured else { return }
        viewModel.bottomSafeAreaInset = measured
        heightConstraint?.constant = computedKeyboardHeight()
    }

    /// 하단 여백이 실제로 먹었는지 / 이중으로 들어갔는지 판정할 수 있는 삼종세트를
    /// App Group 에 남긴다. 시뮬레이터에서는 서드파티 키보드를 띄울 수 없어
    /// 실기기 사용자가 "설정 › 입력 기록"에서 읽어 주는 경로가 유일한 관측 수단이다.
    ///
    /// 판독법: `bounds.height == constraint` 면 우리가 요청한 높이가 곧 실제
    /// 프레임이고 여백은 정확히 한 번 들어간 것. `bounds.height ≈ constraint + 안전영역`
    /// 이면 iOS 가 스트립을 위에 더 얹은 것이라 컨테이너를 키우면 안 되고
    /// 패딩만 넣어야 한다.
    /// 마지막으로 진단에 기록한 컨테이너 높이. `viewDidAppear` 시점의 값은 iOS 가
    /// 아직 자기 잠정 높이로 잡아 둔 것이라 실제와 다르다(위 999 우선순위 주석 참조).
    /// 레이아웃이 정착한 뒤 값이 바뀔 때마다 덮어써야 기록이 실제를 가리킨다.
    private var lastDiagnosticBoundsHeight: CGFloat = -1
    /// 높이를 마지막으로 다시 잡은 폭 (`viewDidLayoutSubviews` — 아이패드 플로팅 전환).
    private var lastLayoutWidth: CGFloat = 0

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 아이패드 플로팅 전환은 viewWillTransition 을 거치지 않을 수 있어, 폭이 실제로 바뀌면 높이를 다시 잡는다.
        // 같은 폭이면 건너뛰고 상수가 같으면 안 건드린다 — 제약 변경이 레이아웃을 다시 부르는 고리를 막는다.
        // 아이패드만 — 아이폰은 기존 세 지점(viewWillAppear · viewWillTransition · 후보 줄 구독)이 그대로 맡는다.
        if traitCollection.userInterfaceIdiom == .pad, view.bounds.width > 0, view.bounds.width != lastLayoutWidth {
            lastLayoutWidth = view.bounds.width
            let height = computedKeyboardHeight()
            if let constraint = heightConstraint, constraint.constant != height { constraint.constant = height }
        }
        EarlyTouchDiagnostics.keyboardHeight = view.bounds.height
        guard view.bounds.height != lastDiagnosticBoundsHeight else { return }
        recordGeometryDiagnostic(measured: view.safeAreaInsets.bottom)
    }

    private static let diagnosticTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM/dd HH:mm:ss"
        return f
    }()

    private func recordGeometryDiagnostic(measured: CGFloat) {
        lastDiagnosticBoundsHeight = view.bounds.height
        // 시각을 함께 남긴다 — 기록이 이번 실행에서 나온 것인지, 업데이트 전 빌드의
        // 잔재인지 사용자가 구분할 수 있어야 판독이 성립한다.
        let stamp = Self.diagnosticTimeFormatter.string(from: Date())
        // 메인 앱 설정/미리보기가 앱 창 값 대신 이 실측값을 쓰도록 남긴다.
        KeyboardSettings.shared.recordMeasuredBottomInset(Double(measured))
        KeyboardSettings.shared.recordKeyboardGeometryDiagnostic(
            String(format: "%@ bounds.h=%.1f constraint=%.1f safeArea.bottom=%.1f 여백=%.1f",
                   stamp, view.bounds.height, heightConstraint?.constant ?? -1,
                   measured, bottomInset()))
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        publishSafeAreaInset()
    }

    /// 후보 바가 떠 있는 동안 컨테이너에 더해 줄 높이.
    private var candidateBarExtraHeight: CGFloat {
        isCandidateBarVisible ? KeyboardMetrics.abbreviationCandidateBarFootprint : 0
    }

    /// 호스트 앱이 포그라운드로 돌아올 때 터치 전달을 되살린다.
    ///
    /// iOS 키보드 익스텐션은 호스트가 백그라운드를 다녀오면 호스팅 뷰가 터치를 더 이상
    /// 받지 않는 상태로 남을 수 있다. `viewDidAppear` 에 이미 같은 복구가 있지만,
    /// 키보드를 **닫지 않고** 앱만 전환하면 뷰 생명주기 콜백이 아예 오지 않아 그 경로가
    /// 돌지 않는다. 그래서 익스텐션용 호스트 알림으로 같은 복구를 건다.
    private func observeHostLifecycle() {
        hostForegroundObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSExtensionHostDidBecomeActive,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // 키보드를 띄운 채 앱만 다녀오면 `viewWillAppear` 의 `loadAll()` 도 돌지 않는다.
            // 그사이 메인 앱에서 바꾼 설정(단축어 편집 등)이 다윈 알림 하나에만 기대게 되는데,
            // 그 알림은 호스트가 정지돼 있던 동안 온 것이거나 0.1초 안의 연속 저장이면
            // (`handleCrossProcessChange` 가 버린다) 놓칠 수 있다. 복귀 시점에 직접 다시 읽는다.
            // 값이 같으면 대입을 건너뛰므로(`assign`) 바뀐 게 없으면 무동작이다.
            //
            // ⚠️ 전체 접근이 켜져 있을 때만. 꺼져 있으면 공유 컨테이너가 없어 키보드 쪽 저장
            // (한손 모드 띠 버튼의 `keyboardPlacement` 등)이 남지 않으므로, 여기서 다시 읽으면
            // 제어 센터만 내렸다 올려도 키보드가 떠 있는 채 원래 값으로 돌아간다. 그 사용자는
            // 앱의 단축어 편집도 어차피 못 받으니 다시 읽어 얻는 것이 없다
            // (`KeyboardHostActiveReloadTests`).
            if self?.hasFullAccess == true {
                KeyboardSettings.shared.loadAll()
            }
            self?.recoverTouchDelivery()
        }

        // 백그라운드로 갈 때는 진행 중이던 제스처/반복 타이머를 정리한다.
        // `viewWillDisappear` 의 정리와 같은 목적인데, 키보드를 띄운 채 앱을 전환하면
        // 그쪽도 불리지 않아 백스페이스 반복이 보이지 않는 필드에 계속 먹힐 수 있다.
        hostBackgroundObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSExtensionHostDidEnterBackground,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.viewModel.resetGestureState()
            // 키보드를 띄운 채 리포트를 보내러 앱을 바꾸면 viewWillDisappear 가 안 온다.
            EarlyTouchDiagnostics.flush(force: true)
        }
    }

    private func recoverTouchDelivery() {
        if let hostingView = keyboardView?.view {
            hostingView.isUserInteractionEnabled = false
            hostingView.isUserInteractionEnabled = true
        }
        // 전환 중 손가락이 떠 있었을 수 있으니 제스처 상태도 초기화한다.
        viewModel.resetGestureState()
    }

    deinit {
        // UIKit 은 UIInputViewController 가 해제된 뒤에도 그 `view` 를 놓지 않는다(빈 컨트롤러도 같다, iOS 27.2 실측).
        // 떼지 않으면 키보드를 새로 만들 때마다 SwiftUI 트리·뷰모델이 통째로(~3MB) 프로세스에 쌓인다 (이슈 #28·#63·#64).
        keyboardView?.view.removeFromSuperview()
        if let hostForegroundObserver {
            NotificationCenter.default.removeObserver(hostForegroundObserver)
        }
        if let hostBackgroundObserver {
            NotificationCenter.default.removeObserver(hostBackgroundObserver)
        }
    }

    /// 후보 바 표시/숨김에 맞춰 키보드 높이를 늘렸다 줄인다.
    /// 이게 없으면 바가 뜨는 순간 기능행(스페이스·엔터)이 화면 밖으로 밀려 잘린다.
    private func observeCandidateBar() {
        // `KeyboardViewModel.isCandidateBarVisible` 과 같은 식 — 뷰의 그리드 배분과 어긋나면 기능행이 잘린다.
        candidateBarCancellable = viewModel.$isAbbreviationCandidateVisible
            .combineLatest(viewModel.$isWordSuggestionBarVisible) { $0 || $1 }
            .removeDuplicates()
            .sink { [weak self] visible in
                guard let self, self.isCandidateBarVisible != visible else { return }
                self.isCandidateBarVisible = visible
                self.heightConstraint?.constant = self.computedKeyboardHeight()
            }
        // 한/영·기호 전환은 글자를 바꾸지 않아 아래 텍스트 훅을 안 지난다 — 후보 언어를 다시 맞춘다.
        // dropFirst: 구독 즉시 오는 현재 값까지 받으면 첫 화면 전에 사전 첫 호출(~100ms)이 돈다 — 처음은 viewDidAppear 몫.
        keyboardModeCancellable = viewModel.$keyboardMode
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] _ in self?.scheduleWordSuggestionRefresh() }
    }

    /// 단어 추천 갱신을 다음 런루프 틱에 한 번만 돌린다. 모든 글자 변경이 이 컨트롤러의 프록시 호출을
    /// 지나므로 여기가 유일한 길목이다(호스트는 우리 삽입에 `textDidChange` 를 안 보낸다). 조합 중
    /// delete+insert 가 키 하나에 여러 번 와도 한 번으로 합친다.
    private func scheduleWordSuggestionRefresh() {
        guard !wordSuggestionRefreshPending else { return }
        wordSuggestionRefreshPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.wordSuggestionRefreshPending = false
            self.viewModel.refreshWordSuggestions()
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { [weak self] _ in
            guard let self else { return }
            let bounds = UIScreen.main.bounds
            let screenShort = min(bounds.width, bounds.height)
            let screenLong = max(bounds.width, bounds.height)
            let isPad = KeyboardMetrics.usesPadMetrics(
                isPad: self.traitCollection.userInterfaceIdiom == .pad, keyboardWidth: size.width)
            let isLandscape = KeyboardMetrics.isLandscapeKeyboard(
                keyboardWidth: size.width, screenShort: screenShort, screenLong: screenLong)
            self.heightConstraint?.constant = KeyboardMetrics.keyboardHeight(
                isPad: isPad, isLandscape: isLandscape, screenShort: screenShort, screenLong: screenLong,
                scale: KeyboardSettings.shared.keyboardHeightScale)
                + self.candidateBarExtraHeight
                + self.bottomInset()
        })
    }

    /// 설정 › 외형의 테마 모드(시스템/라이트/다크)를 키보드에 적용한다.
    ///
    /// v2.2.4 까지는 이 설정을 저장만 하고 아무 데서도 읽지 않았다(이슈 #30).
    /// 배경(`systemGray6`)과 프리셋 키 색은 모두 trait 를 따르는 동적 색이므로
    /// 컨트롤러의 스타일 하나만 덮어쓰면 자식 호스팅 컨트롤러와 SwiftUI 트리
    /// 전체가 따라온다(뷰가 아니라 컨트롤러에 거는 이유 — 자식 VC 는 trait 를
    /// 부모 VC 에서 받는다). 설정은
    /// 메인 앱에서만 바뀌고 키보드가 다시 뜰 때 `loadAll()` 로 들어오므로
    /// 관찰자 없이 `viewWillAppear` 에서 적용하면 충분하다.
    private func applyAppearanceMode() {
        overrideUserInterfaceStyle =
            KeyboardSettings.shared.themeSettings.appearanceMode.userInterfaceStyle
    }

    /// `loadAll()` reassigns every @Published on each cross-process change, so
    /// `removeDuplicates()` is required or this fires on unrelated edits.
    private func observeHeightScale() {
        heightScaleCancellable = KeyboardSettings.shared.$keyboardHeightScale
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                guard let self else { return }
                self.heightConstraint?.constant = self.computedKeyboardHeight()
            }
    }

    /// `loadAll()` 이 매 변경마다 모든 @Published 를 재대입하므로
    /// `removeDuplicates()` 없이는 무관한 설정 편집에도 발화한다.
    private func observeBottomInset() {
        KeyboardSettings.shared.$keyboardAutoBottomInsetEnabled
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                guard let self else { return }
                self.heightConstraint?.constant = self.computedKeyboardHeight()
            }
            .store(in: &bottomInsetCancellables)

        KeyboardSettings.shared.$keyboardExtraBottomInset
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                guard let self else { return }
                self.heightConstraint?.constant = self.computedKeyboardHeight()
            }
            .store(in: &bottomInsetCancellables)
    }

    private func setupKeyboardView() {
        let earlyTouch = EarlyTouchRecognizer()
        let rootView = KeyboardView(
            viewModel: viewModel,
            gestureState: viewModel.gestureState,
            popupState: viewModel.popupState
        )
        .environment(\.earlyTouchRegistry, earlyTouch.registry)
        .ignoresSafeArea(.all)
        let hostingController = UIHostingController(rootView: rootView)
        hostingController.view.backgroundColor = .clear
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(hostingController)
        view.addSubview(hostingController.view)
        // 하단 절반 키의 누름 시작을 SwiftUI 인식 대기 없이 받는다 (`EarlyTouch.swift`).
        hostingController.view.addGestureRecognizer(earlyTouch)
        EarlyTouchDiagnostics.startRecording()
        hostingController.didMove(toParent: self)

        NSLayoutConstraint.activate([
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hostingController.view.topAnchor.constraint(equalTo: view.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        keyboardView = hostingController
    }

    override func textWillChange(_ textInput: UITextInput?) {
        // A text edit is starting. Mark it so the selectionDidChange that
        // rides along with our own insert/delete is not mistaken for the
        // user tapping elsewhere.
        isProgrammaticTextChange = true
    }

    override func textDidChange(_ textInput: UITextInput?) {
        // Reset composer state when text field is cleared externally
        // (e.g., when user sends a message and the app clears the input field)
        // Only reset if the text field is completely empty
        if textDocumentProxy.documentContextBeforeInput == nil &&
           textDocumentProxy.documentContextAfterInput == nil {
            viewModel.resetComposer()
        }
        // Clear on the NEXT runloop tick: the selectionDidChange caused by
        // this same edit fires synchronously before we return here, so the
        // flag must stay set until the edit fully settles.
        DispatchQueue.main.async { [weak self] in
            self?.isProgrammaticTextChange = false
            // 영문 문장 첫 글자 대문자: 우리 삽입/호스트 편집/캐럿 탭 모두 여기를
            // 지난다. **다음 런루프 틱**에서 읽는 게 중요하다 — 콜백 안에서 바로
            // `documentContextBeforeInput` 을 읽으면 방금 넣은 문자가 아직 반영되지
            // 않은 호스트가 있어(". " 를 넣었는데 "." 로 읽힘) 자동 대문자가
            // 될 때도 있고 안 될 때도 있는 간헐 증상이 된다.
            self?.viewModel.refreshAutoCapitalization()
        }
        scheduleWordSuggestionRefresh()
    }

    override func selectionWillChange(_ textInput: UITextInput?) {}

    override func selectionDidChange(_ textInput: UITextInput?) {
        // Selection moved without an accompanying text edit ⇒ the user
        // tapped elsewhere in the host field; iOS already repositioned the
        // caret. Freeze the composer so the next keystroke starts fresh at
        // the new caret. Our programmatic caret moves (moveCursor /
        // auto-bracket) also land here but already cleared the composer, so
        // handleExternalCursorMove is a harmless no-op there.
        if isProgrammaticTextChange { return }
        viewModel.handleExternalCursorMove()
        scheduleWordSuggestionRefresh()
    }
}

// MARK: - KeyboardViewModelDelegate
extension KeyboardViewController: KeyboardViewModelDelegate {
    func insertText(_ text: String) {
        textDocumentProxy.insertText(text)
        scheduleWordSuggestionRefresh()
    }

    func deleteBackward() {
        textDocumentProxy.deleteBackward()
        scheduleWordSuggestionRefresh()
    }

    func updateComposingText(from previous: String, to current: String) {
        // iOS keyboard extensions don't support marked text directly,
        // so we simulate it by deleting the previous composing text
        // and inserting the new composing text.

        // Delete previous composing characters
        for _ in previous {
            textDocumentProxy.deleteBackward()
        }

        // Insert new composing characters
        if !current.isEmpty {
            textDocumentProxy.insertText(current)
        }
        scheduleWordSuggestionRefresh()
    }

    func switchToNextKeyboard() {
        advanceToNextInputMode()
    }

    func hideKeyboard() {
        dismissKeyboard()
    }

    func triggerHapticFeedback() {
        HapticManager.shared.playTap()
        playClickSoundIfEnabled()
    }

    /// 레이어 전환 키: 햅틱만 레이어 전환 쪽으로 바꾸고 클릭 사운드는 다른 키와 같다 (이슈 #41).
    func triggerLayerSwitchFeedback() {
        HapticManager.shared.playLayerSwitch()
        playClickSoundIfEnabled()
    }

    /// 롱키 팝업이 열린 순간. 누를 때 이미 클릭했으므로 사운드는 다시 내지 않는다.
    func triggerLongPressFeedback() {
        HapticManager.shared.playLongPress()
    }

    /// 커스텀음은 전체 접근이 켜져 있을 때만 — 꺼져 있으면 App Group 이 막혀 이 설정이 애초에
    /// 키보드에 오지 않고, 세션을 켤 근거도 없다. 그 밖에는 기본음(1104).
    private func playClickSoundIfEnabled() {
        let settings = KeyboardSettings.shared
        guard settings.clickSoundEnabled else { return }
        ClickSoundPlayer.playKeyClick(
            custom: settings.customClickSoundEnabled && hasFullAccess ? settings.customClickSound : nil,
            volume: settings.clickSoundVolume,
            headphonesUseMediaVolume: settings.customClickSoundHeadphonesUseMediaVolume)
    }

    func moveCursor(by offset: Int) {
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
        scheduleWordSuggestionRefresh()
    }

    func textBeforeCursor() -> String? {
        textDocumentProxy.documentContextBeforeInput
    }

    func textAfterCursor() -> String? {
        textDocumentProxy.documentContextAfterInput
    }

    func hostHasText() -> Bool {
        textDocumentProxy.hasText
    }

    func hostHasSelection() -> Bool {
        !(textDocumentProxy.selectedText ?? "").isEmpty
    }

    /// 대문자화가 명백히 틀린 필드만 걸러낸다. `autocapitalizationType` 은
    /// 쓰지 않는다 — 실기기에서 평범한 빈 입력창도 `.none` 으로 와서 기능 자체를
    /// 막았다(2026-09-02 진단 `allows=false`). 비밀번호 같은 시큐어 필드는 캐럿 앞
    /// 문맥을 아예 주지 않아 `shouldArmAutoCapitalization` 이 이미 판정을 포기한다.
    func hostAllowsAutoCapitalization() -> Bool {
        switch textDocumentProxy.keyboardType {
        case .emailAddress, .URL, .webSearch,
             .numberPad, .phonePad, .decimalPad, .namePhonePad, .asciiCapableNumberPad:
            return false
        default:
            break
        }
        // 로그인 폼의 이메일란은 키보드 타입을 `.default` 로 두고 용도만
        // `textContentType` 으로 선언하는 경우가 많다 — 실기기 B1 실패의 원인.
        switch textDocumentProxy.textContentType {
        case .some(.emailAddress), .some(.username), .some(.password),
             .some(.newPassword), .some(.oneTimeCode), .some(.URL),
             .some(.telephoneNumber), .some(.creditCardNumber):
            return false
        default:
            return true
        }
    }

    func hostInputTraitsDebugInfo() -> String {
        let content = textDocumentProxy.textContentType?.rawValue ?? "nil"
        return "kbType=\(textDocumentProxy.keyboardType?.rawValue ?? -1) autoCap=\(textDocumentProxy.autocapitalizationType?.rawValue ?? -1) content=\(content)"
    }
}
