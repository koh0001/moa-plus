// AVFoundation 우산 전체가 아니라 AVAudioPlayer·AVAudioSession·AVAudioFile 이 든 AVFAudio 만 — 기본음 사용자도 익스텐션에 링크된다.
import AVFAudio
import AudioToolbox

/// raw value는 App Group 저장값이다. 기존 5종은 click_<raw>.caf, ASMR은 키별 WAV를 쓴다.
enum CustomClickSound: String, CaseIterable {
    case clicky
    case linear
    case capacitive
    case laptop
    case typewriter
    case asmrClicky
    case asmrCreamy
    case asmrDeepThock
    case asmrPoppy
    case asmrSoft
    case asmrWood
    case asmrGlass
    case asmrTypewriter

    static let defaultSound: CustomClickSound = .clicky

    var fileName: String { "click_\(rawValue)" }

    var packFolder: String? {
        switch self {
        case .clicky, .linear, .capacitive, .laptop, .typewriter: return nil
        case .asmrClicky:     return "01_blue_click"
        case .asmrCreamy:     return "02_creamy"
        case .asmrDeepThock:  return "03_deep_thock"
        case .asmrPoppy:      return "04_pop"
        case .asmrSoft:       return "05_soft"
        case .asmrWood:       return "06_wood"
        case .asmrGlass:      return "07_glass"
        case .asmrTypewriter: return "08_typewriter"
        }
    }

    var displayName: String {
        switch self {
        case .clicky:     return "청축"
        case .linear:     return "적축"
        case .capacitive: return "무접점"
        case .laptop:     return "노트북"
        case .typewriter: return "타자기"
        case .asmrClicky:     return "청축 Clicky"
        case .asmrCreamy:     return "크리미 Creamy"
        case .asmrDeepThock:  return "딥 토크 Deep Thock"
        case .asmrPoppy:      return "팝 Poppy"
        case .asmrSoft:       return "저소음 Soft"
        case .asmrWood:       return "우드 Wood"
        case .asmrGlass:      return "유리 Glass"
        case .asmrTypewriter: return "타자기 Typewriter"
        }
    }

    var detail: String {
        switch self {
        case .clicky:     return "또렷한 찰칵"
        case .linear:     return "부드러운 탁"
        case .capacitive: return "묵직한 도각"
        case .laptop:     return "짧고 가벼운 톡"
        case .typewriter: return "금속성 탁, 잔향"
        case .asmrClicky:     return "선명하게 찰칵찰칵"
        case .asmrCreamy:     return "부드럽고 쫀득한 소리"
        case .asmrDeepThock:  return "묵직하게 도각도각"
        case .asmrPoppy:      return "경쾌하게 팡팡"
        case .asmrSoft:       return "조용하고 부드러운 타건음"
        case .asmrWood:       return "마른 나무를 톡톡"
        case .asmrGlass:      return "맑고 짧은 유리 울림"
        case .asmrTypewriter: return "두 번에 걸쳐 철컥"
        }
    }
}

enum ClickKey: String, CaseIterable {
    case key, space, delete, `return`

    var count: Int { self == .key ? 8 : 3 }
}

/// 키 종류별로 순환해 같은 샘플이 연속 재생되지 않게 한다.
struct ClickRotation {
    private var next: [ClickKey: Int] = [:]

    mutating func take(_ key: ClickKey, count: Int) -> Int {
        let index = next[key, default: 0] % count
        next[key] = (index + 1) % count
        return index
    }
}

/// 키 클릭음. 기본음 = 시스템 사운드 1104(음량 조절 불가), 커스텀음 = 번들 파일 + 음량.
///
/// 커스텀음은 소리가 나가는 곳에 따라 두 길로 낸다(실기기 iPhone 16 Pro, 2026-12-21 확인):
/// - 내장 스피커: `AVAudioPlayer` + `.ambient` — 미디어 음량을 따르고 무음 모드에서 안 난다.
///   플레이어 음량(0~1)은 미디어 음량에 곱하는 배율이라 1.0 위로는 못 올린다 — 크기는 파일이 정한다(생성 스크립트 참고).
/// - 그 밖(이어폰·블루투스 등): `.ambient` 는 무음 모드에도 음악처럼 나므로 1104 와 같은 시스템 사운드로 낸다 —
///   무음 모드에서 안 난다. 시스템 사운드엔 음량 인자가 없어 음량은 샘플에 곱한 임시 파일로 만든다.
///   스피커로는 이 길을 안 쓴다 — 벨소리·미디어 음량 어느 쪽도 안 따르고 작았다.
///   이어폰에서는 이 길이 너무 작다(실기기) — 설정 `customClickSoundHeadphonesUseMediaVolume` 을 켜면 이어폰도
///   플레이어로 낸다(크고 미디어 음량을 따르지만 무음 모드에서도 이어폰으로 난다 — 무음 스위치를 읽는 공개 API 가 없다).
/// 플레이어는 미디어 음량이 높을 때 스스로 줄인다(`mediaVolumeGain`) — 미디어 음량 따라 오르내림이 너무 크다는 실기기 피드백.
final class ClickSoundPlayer {
    static let shared = ClickSoundPlayer()

    private var players: [ClickKey: [AVAudioPlayer]] = [:]
    private var loadedSound: CustomClickSound?
    private var rotation = ClickRotation()
    private var isReady = false
    private var systemSound: (ids: [ClickKey: [SystemSoundID]], sound: CustomClickSound, percent: Int)?
    private var scaledFiles: [URL] = []
    private var routeOutputs: [AVAudioSession.Port] = []
    private var headphonesUseMediaVolume = false
    private var usesSystemSound: Bool {
        Self.prefersSystemSound(outputs: routeOutputs, headphonesUseMediaVolume: headphonesUseMediaVolume)
    }
    private var outputVolume: Float = 1
    private var outputVolumeObservation: NSKeyValueObservation?
    /// 준비가 한 번 실패하면 다음 `prepare`(키보드가 다시 뜰 때)까지 다시 시도하지 않는다 —
    /// 통화 중 등 세션을 못 켜는 동안 키마다 동기 세션 호출·파일 I/O 를 반복하지 않기 위해.
    private var failedSincePrepare = false

    private init() {
        // 키마다 경로를 묻지 않고 바뀔 때만 다시 읽는다. 싱글턴이라 관찰자를 지우지 않는다.
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.refreshRoute()
        }
        refreshRoute()
        let session = AVAudioSession.sharedInstance()
        outputVolume = session.outputVolume
        outputVolumeObservation = session.observe(\.outputVolume) { [weak self] session, _ in
            let volume = session.outputVolume
            DispatchQueue.main.async { self?.outputVolume = volume }
        }
    }

    /// 키 하나의 클릭. `custom` 이 nil 이면 기본음. 커스텀음이 실패하면(파일·세션) 기본음으로 대신한다.
    /// 앱 설정 화면 미리듣기와 키보드가 같이 쓴다.
    static func playKeyClick(custom: CustomClickSound?, volume: Double, headphonesUseMediaVolume: Bool, key: ClickKey = .key) {
        if let custom, shared.play(custom, volume: volume, headphonesUseMediaVolume: headphonesUseMediaVolume, key: key) { return }
        AudioServicesPlaySystemSound(KeyboardMetrics.clickSoundID)
    }

    /// 내장 스피커가 아니면(이어폰·블루투스·출력 없음) 시스템 사운드 — 설정으로 이어폰도 플레이어를 고르지 않았다면.
    static func prefersSystemSound(outputs: [AVAudioSession.Port], headphonesUseMediaVolume: Bool) -> Bool {
        !outputs.contains(.builtInSpeaker) && !headphonesUseMediaVolume
    }

    /// 플레이어 음량에 곱하는 배율. 미디어 음량이 무릎(50%) 위면 한 칸(1/16)마다 1.5dB 씩 덜어 오르내림 폭을 줄인다(100% = -12dB).
    /// 낮은 쪽은 키울 수 없다(플레이어 음량 상한 1.0).
    /// shortcut: 기울기는 iOS 미디어 음량 한 칸 ≈ 3dB 라는 가정(2:1 압축) — 실기기에서 여전히 크게 오르내리거나 높은 음량에서 작으면 조정.
    static func mediaVolumeGain(outputVolume: Float) -> Float {
        let knee: Float = 0.5
        guard outputVolume.isFinite, outputVolume > knee else { return 1 }
        return pow(10, -24 * (min(outputVolume, 1) - knee) / 20)
    }

    /// 지금 경로의 소리를 미리 준비한다. 소리는 내지 않는다 — 예전에 키보드가 뜰 때마다
    /// 무조건 클릭하던 예열을 걷어낸 이유(`KeyboardViewController.viewDidLoad`).
    @discardableResult
    func prepare(_ sound: CustomClickSound, volume: Double, headphonesUseMediaVolume: Bool, preview: Bool = false) -> Bool {
        failedSincePrepare = false
        self.headphonesUseMediaVolume = headphonesUseMediaVolume
        refreshRoute()
        return usesSystemSound ? loadSystemSound(sound, volume: volume, preview: preview) : activate(sound)
    }

    /// 실패하면 false — 호출부가 기본음을 낸다.
    func play(_ sound: CustomClickSound, volume: Double, headphonesUseMediaVolume: Bool, key: ClickKey = .key) -> Bool {
        self.headphonesUseMediaVolume = headphonesUseMediaVolume
        return usesSystemSound ? playSystemSound(sound, volume: volume, key: key) : playPlayer(sound, volume: volume, key: key)
    }

    private func refreshRoute() {
        routeOutputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType)
    }

    // MARK: 내장 스피커 — AVAudioPlayer

    private func playPlayer(_ sound: CustomClickSound, volume: Double, key: ClickKey) -> Bool {
        guard (isReady && loadedSound == sound) || (!failedSincePrepare && activate(sound)) else { return false }
        let kind: ClickKey = sound.packFolder == nil ? .key : key
        guard let pool = players[kind], !pool.isEmpty else { return false }
        let player = pool[rotation.take(kind, count: pool.count)]
        player.volume = KeyboardMetrics.clickSoundAmplitude(volume) * Self.mediaVolumeGain(outputVolume: outputVolume)
        player.currentTime = 0
        if player.play() { return true }
        // 통화 등으로 세션이 끊겼다 — 한 번만 다시 켜 본다.
        isReady = false
        if activate(sound), player.play() { return true }
        isReady = false
        failedSincePrepare = true
        return false
    }

    private func activate(_ sound: CustomClickSound) -> Bool {
        if isReady, loadedSound == sound { return true }
        isReady = false
        do {
            // .ambient: 다른 앱 음악과 섞이고 무음 모드에서 스피커로는 안 난다.
            // 기본 카테고리 .soloAmbient 나 .playback 은 키를 누를 때마다 호스트 앱의 음악을 끊는다.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient)
            try session.setActive(true)
            // 켜기 전 값은 믿을 수 없고 KVO 는 바뀔 때만 온다 — 켠 직후 다시 읽는다.
            outputVolume = session.outputVolume
            if loadedSound != sound || players.isEmpty {
                // 기존 단일 음원은 연타용 3개, ASMR은 선택한 팩의 각 변형을 한 번씩 준비한다.
                players.removeAll()
                loadedSound = nil
                for kind in sound.packFolder == nil ? [ClickKey.key] : ClickKey.allCases {
                    let count = sound.packFolder == nil ? 3 : kind.count
                    players[kind] = try (0..<count).map { index in
                        let url = try Self.fileURL(for: sound, percent: 100, key: kind, index: index)
                        return try AVAudioPlayer(contentsOf: url)
                    }
                }
                loadedSound = sound
                rotation = ClickRotation()
            }
            for pool in players.values { pool.forEach { $0.prepareToPlay() } }
            isReady = true
        } catch {
            failedSincePrepare = true
        }
        return isReady
    }

    // MARK: 이어폰 등 — 시스템 사운드

    private func playSystemSound(_ sound: CustomClickSound, volume: Double, key: ClickKey) -> Bool {
        let percent = Self.percent(volume)
        let isLoaded = systemSound?.sound == sound && systemSound?.percent == percent
        guard isLoaded || (!failedSincePrepare && loadSystemSound(sound, volume: volume)),
              let ids = systemSound?.ids[sound.packFolder == nil ? .key : key], !ids.isEmpty else { return false }
        AudioServicesPlaySystemSound(ids[rotation.take(key, count: ids.count)])
        return true
    }

    private func loadSystemSound(_ sound: CustomClickSound, volume: Double, preview: Bool = false) -> Bool {
        let percent = Self.percent(volume)
        // 설정의 음량 슬라이더를 움직일 때마다 17개를 변환하지 않는다.
        let single = preview || sound.packFolder == nil
        if systemSound?.sound == sound, systemSound?.percent == percent,
           single || systemSound?.ids[.space] != nil { return true }
        var ids: [ClickKey: [SystemSoundID]] = [:]
        var files: [URL] = []
        do {
            for kind in single ? [ClickKey.key] : ClickKey.allCases {
                for index in 0..<(single ? 1 : kind.count) {
                    let url = try Self.fileURL(for: sound, percent: percent, key: kind, index: index)
                    if percent < 100 { files.append(url) }
                    var id: SystemSoundID = 0
                    let status = AudioServicesCreateSystemSoundID(url as CFURL, &id)
                    guard status == noErr else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
                    ids[kind, default: []].append(id)
                }
            }
            if let old = systemSound {
                for pool in old.ids.values { for id in pool { AudioServicesDisposeSystemSoundID(id) } }
            }
            for url in scaledFiles where !files.contains(url) { try? FileManager.default.removeItem(at: url) }
            systemSound = (ids, sound, percent)
            scaledFiles = files
            return true
        } catch {
            for pool in ids.values { for id in pool { AudioServicesDisposeSystemSoundID(id) } }
            for url in files { try? FileManager.default.removeItem(at: url) }
            failedSincePrepare = true
            return false
        }
    }

    private static func percent(_ volume: Double) -> Int {
        Int((KeyboardMetrics.clampedClickSoundVolume(volume) * 100).rounded())
    }

    /// 그 음량의 소리 파일. 100% 는 번들 파일, 그 밖에는 샘플에 음량을 곱한 임시 파일.
    static func fileURL(for sound: CustomClickSound, percent: Int, key: ClickKey = .key, index: Int = 0) throws -> URL {
        let folder = sound.packFolder
        let name = folder == nil ? sound.fileName : String(format: "%@_%02d", key.rawValue, index + 1)
        guard let source = Bundle.main.url(forResource: name, withExtension: folder == nil ? "caf" : "wav",
                                           subdirectory: folder) else {
            throw CocoaError(.fileNoSuchFile)
        }
        guard percent < 100 else { return source }
        let input = try AVAudioFile(forReading: source)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: AVAudioFrameCount(input.length)) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try input.read(into: buffer)
        let gain = KeyboardMetrics.clickSoundAmplitude(Double(percent) / 100)
        for channel in 0..<Int(buffer.format.channelCount) {
            guard let samples = buffer.floatChannelData?[channel] else { throw CocoaError(.fileReadCorruptFile) }
            for i in 0..<Int(buffer.frameLength) { samples[i] *= gain }
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(folder ?? "classic")_\(name)_\(percent).caf")
        try? FileManager.default.removeItem(at: url)
        // 블록 안에서만 살려 둔다 — AVAudioFile 이 해제돼야 파일이 닫힌다.
        try {
            let output = try AVAudioFile(forWriting: url, settings: input.fileFormat.settings,
                                         commonFormat: input.processingFormat.commonFormat,
                                         interleaved: input.processingFormat.isInterleaved)
            try output.write(from: buffer)
        }()
        return url
    }
}
