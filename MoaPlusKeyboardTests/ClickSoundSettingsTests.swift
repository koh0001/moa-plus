import XCTest
import AVFAudio
@testable import MoaPlusKeyboard

/// 키 클릭 소리 종류(기본음 1104 / 커스텀음 + 음량) 가드.
///
/// 기본음이 기본값이어야 업데이트만으로 기존 사용자의 클릭 소리가 바뀌지 않는다.
/// 음량은 저장값이 망가져도(NaN·범위 밖) 플레이어에 그대로 들어가지 않아야 한다.
final class ClickSoundSettingsTests: XCTestCase {

    private var defaults: UserDefaults!
    private var saved: [String: Any?] = [:]
    private let keys = ["clickSoundEnabled", "customClickSoundEnabled", "clickSoundVolume", "customClickSound",
                        "customClickSoundHeadphonesUseMediaVolume"]

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: KeyboardSettings.appGroupId))
        saved = Dictionary(uniqueKeysWithValues: keys.map { ($0, defaults.object(forKey: $0)) })
    }

    override func tearDown() {
        for (key, value) in saved {
            if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        KeyboardSettings.shared.loadAll()
    }

    // MARK: - 기본값

    func test_noStoredValue_defaultsToSystemSoundAndDefaultVolume() {
        keys.forEach { defaults.removeObject(forKey: $0) }
        let settings = KeyboardSettings.shared
        settings.loadAll()

        XCTAssertFalse(settings.customClickSoundEnabled, "기본값은 기본음(1104)이어야 한다")
        XCTAssertEqual(settings.clickSoundVolume, KeyboardMetrics.defaultClickSoundVolume, accuracy: 0.0001)
        XCTAssertEqual(settings.customClickSound, .defaultSound)
        XCTAssertFalse(settings.customClickSoundHeadphonesUseMediaVolume, "기본은 이어폰에서도 무음 모드를 지키는 시스템 사운드")
    }

    func test_resetAll_returnsToSystemSoundAndDefaultVolume() {
        let settings = KeyboardSettings.shared
        settings.customClickSoundEnabled = true
        settings.clickSoundVolume = 0.3
        settings.customClickSound = .typewriter
        settings.customClickSoundHeadphonesUseMediaVolume = true

        settings.resetAll()

        XCTAssertFalse(settings.customClickSoundHeadphonesUseMediaVolume)

        XCTAssertFalse(settings.customClickSoundEnabled)
        XCTAssertEqual(settings.customClickSound, .defaultSound)
        XCTAssertEqual(settings.clickSoundVolume, KeyboardMetrics.defaultClickSoundVolume, accuracy: 0.0001)
    }

    // MARK: - 저장·복원

    func test_storedChoiceAndVolume_surviveReload() {
        let settings = KeyboardSettings.shared
        settings.customClickSoundEnabled = true
        settings.clickSoundVolume = 0.45
        settings.customClickSound = .capacitive
        settings.customClickSoundHeadphonesUseMediaVolume = true

        // 키보드 익스텐션은 앱의 메모리를 못 보고 저장소만 읽는다
        XCTAssertEqual(defaults.object(forKey: "customClickSoundEnabled") as? Bool, true)
        settings.loadAll()

        XCTAssertTrue(settings.customClickSoundEnabled)
        XCTAssertEqual(settings.clickSoundVolume, 0.45, accuracy: 0.0001)
        XCTAssertEqual(settings.customClickSound, .capacitive)
        XCTAssertTrue(settings.customClickSoundHeadphonesUseMediaVolume)
    }

    /// 다음 버전에서 소리를 빼거나 이름을 바꿔도, 모르는 저장값은 기본 소리로 떨어져야 한다.
    func test_unknownStoredSound_fallsBackToDefault() {
        defaults.set("removed-sound", forKey: "customClickSound")
        KeyboardSettings.shared.loadAll()
        XCTAssertEqual(KeyboardSettings.shared.customClickSound, .defaultSound)
    }

    func test_outOfRangeStoredVolume_isClampedOnLoad() {
        let settings = KeyboardSettings.shared

        defaults.set(5.0, forKey: "clickSoundVolume")
        settings.loadAll()
        XCTAssertEqual(settings.clickSoundVolume, KeyboardMetrics.clickSoundVolumeRange.upperBound, accuracy: 0.0001)

        defaults.set(-1.0, forKey: "clickSoundVolume")
        settings.loadAll()
        XCTAssertEqual(settings.clickSoundVolume, KeyboardMetrics.clickSoundVolumeRange.lowerBound, accuracy: 0.0001)
    }

    func test_clamp_nanAndInfinity_fallBackToDefault() {
        XCTAssertEqual(KeyboardMetrics.clampedClickSoundVolume(.nan), KeyboardMetrics.defaultClickSoundVolume)
        XCTAssertEqual(KeyboardMetrics.clampedClickSoundVolume(.infinity), KeyboardMetrics.defaultClickSoundVolume)
        XCTAssertEqual(KeyboardMetrics.clampedClickSoundVolume(0.5), 0.5)
    }

    // MARK: - 음원 파일

    /// 테스트 호스트는 메인 앱이다 — 설정 화면 미리듣기가 쓰는 파일이 앱 번들에 들어갔는지 본다.
    /// 소리를 다시 만들 때도 짧은 클릭이어야 한다: 플레이어 3개를 돌려 쓰므로 길면 연타에서 앞 소리가 끊긴다.
    func test_everyClassicClickSound_isBundledShortAndDecodable() throws {
        for sound in CustomClickSound.allCases where sound.packFolder == nil {
            let url = try XCTUnwrap(Bundle.main.url(forResource: sound.fileName, withExtension: "caf"),
                                    "\(sound.fileName).caf 가 메인 앱 번들에 없다 — pbxproj 의 MoaPlus 멤버십 예외 목록 확인")
            let file = try AVAudioFile(forReading: url)
            let duration = Double(file.length) / file.fileFormat.sampleRate
            XCTAssertGreaterThan(duration, 0, sound.rawValue)
            XCTAssertLessThan(duration, 0.15, "\(sound.rawValue): 클릭음이 길면 연타 때 앞 소리가 끊긴다")
        }
    }

    func test_asmrRotation_cyclesEachKindIndependently() {
        var rotation = ClickRotation()
        for i in 0..<16 {
            for kind in ClickKey.allCases {
                XCTAssertEqual(rotation.take(kind, count: kind.count), i % kind.count)
            }
        }
    }

    func test_asmrPack_all136SamplesAreBundledAndDecodable() throws {
        let sounds = CustomClickSound.allCases.filter { $0.packFolder != nil }
        XCTAssertEqual(sounds.count, 8)
        var urls = Set<URL>()
        for sound in sounds {
            let folder = try XCTUnwrap(sound.packFolder)
            for key in ClickKey.allCases {
                XCTAssertEqual(key.count, key == .key ? 8 : 3)
                for index in 0..<key.count {
                    let url = try ClickSoundPlayer.fileURL(for: sound, percent: 100, key: key, index: index)
                    XCTAssertEqual(url.deletingLastPathComponent().lastPathComponent, folder)
                    XCTAssertEqual(url.lastPathComponent, "\(key.rawValue)_0\(index + 1).wav")
                    XCTAssertTrue(urls.insert(url).inserted, url.path)
                    let file = try AVAudioFile(forReading: url)
                    XCTAssertEqual(file.fileFormat.sampleRate, 44_100)
                    XCTAssertEqual(file.fileFormat.channelCount, 1)
                    XCTAssertEqual(file.length, 4_851)
                    XCTAssertGreaterThan(try peakAndLength(url).0, 0, url.path)
                }
            }
        }
        XCTAssertEqual(urls.count, 136)
    }

    func test_asmrScaledFiles_keepKeyAndVariantSeparate() throws {
        let original = try ClickSoundPlayer.fileURL(for: .asmrWood, percent: 100, key: .space, index: 1)
        let scaled = try ClickSoundPlayer.fileURL(for: .asmrWood, percent: 50, key: .space, index: 1)
        let other = try ClickSoundPlayer.fileURL(for: .asmrWood, percent: 50, key: .space, index: 0)
        let regular = try ClickSoundPlayer.fileURL(for: .asmrWood, percent: 50, key: .key, index: 1)
        defer {
            for url in [scaled, other, regular] { try? FileManager.default.removeItem(at: url) }
        }
        XCTAssertEqual(Set([scaled, other, regular]).count, 3)
        let (peak, length) = try peakAndLength(original)
        let (scaledPeak, scaledLength) = try peakAndLength(scaled)
        XCTAssertEqual(scaledLength, length)
        XCTAssertEqual(scaledPeak, peak * 0.25, accuracy: 0.001)
    }

    /// 이어폰 쪽은 시스템 사운드라 음량 인자가 없다 — 50% 파일의 피크는 원본의 1/4(제곱 곡선), 길이는 같다.
    func test_scaledFile_multipliesSamplesByVolume() throws {
        let original = try ClickSoundPlayer.fileURL(for: .clicky, percent: 100)
        XCTAssertEqual(original, Bundle.main.url(forResource: "click_clicky", withExtension: "caf"), "100% 는 번들 파일 그대로")
        let scaled = try ClickSoundPlayer.fileURL(for: .clicky, percent: 50)
        XCTAssertNotEqual(scaled, original)
        let (originalPeak, originalLength) = try peakAndLength(original)
        let (scaledPeak, scaledLength) = try peakAndLength(scaled)
        XCTAssertEqual(scaledLength, originalLength)
        XCTAssertEqual(scaledPeak, originalPeak * 0.25, accuracy: 0.001)
    }

    /// `.ambient` 는 무음 모드에도 이어폰으로 나므로(실기기), 내장 스피커가 아니면 1104 와 같은 시스템 사운드로 낸다.
    func test_onlyBuiltInSpeaker_usesPlayer() {
        XCTAssertFalse(ClickSoundPlayer.prefersSystemSound(outputs: [.builtInSpeaker], headphonesUseMediaVolume: false))
        XCTAssertTrue(ClickSoundPlayer.prefersSystemSound(outputs: [.bluetoothA2DP], headphonesUseMediaVolume: false))
        XCTAssertTrue(ClickSoundPlayer.prefersSystemSound(outputs: [.headphones], headphonesUseMediaVolume: false))
        XCTAssertTrue(ClickSoundPlayer.prefersSystemSound(outputs: [], headphonesUseMediaVolume: false), "출력을 모르면 무음 모드를 확실히 지키는 쪽")
    }

    /// 이어폰 시스템 사운드는 너무 작다(실기기) — 설정을 켜면 이어폰도 플레이어.
    func test_headphonesUseMediaVolume_usesPlayerEverywhere() {
        XCTAssertFalse(ClickSoundPlayer.prefersSystemSound(outputs: [.headphones], headphonesUseMediaVolume: true))
        XCTAssertFalse(ClickSoundPlayer.prefersSystemSound(outputs: [.bluetoothA2DP], headphonesUseMediaVolume: true))
        XCTAssertFalse(ClickSoundPlayer.prefersSystemSound(outputs: [.builtInSpeaker], headphonesUseMediaVolume: true))
    }

    /// 슬라이더는 귀에 고르게 — 직선이면 위쪽 절반이 -6dB 뿐이다. 끝값 100% 는 파일 그대로.
    func test_clickSoundAmplitude_isSquareCurve() {
        XCTAssertEqual(KeyboardMetrics.clickSoundAmplitude(1.0), 1)
        XCTAssertEqual(KeyboardMetrics.clickSoundAmplitude(0.5), 0.25, accuracy: 0.0001)
        XCTAssertEqual(KeyboardMetrics.clickSoundAmplitude(0.1), 0.01, accuracy: 0.0001)
        XCTAssertEqual(KeyboardMetrics.clickSoundAmplitude(.nan), 1, "망가진 값은 기본(100%)")
    }

    /// 미디어 음량이 높을수록 덜 키운다 — 낮은 쪽은 그대로(1.0), 위로는 줄기만 하고 계속 작아진다.
    func test_mediaVolumeGain_compressesOnlyAboveKnee() {
        XCTAssertEqual(ClickSoundPlayer.mediaVolumeGain(outputVolume: 0.2), 1)
        XCTAssertEqual(ClickSoundPlayer.mediaVolumeGain(outputVolume: 0.5), 1)
        let mid = ClickSoundPlayer.mediaVolumeGain(outputVolume: 0.75)
        let top = ClickSoundPlayer.mediaVolumeGain(outputVolume: 1)
        XCTAssertLessThan(mid, 1)
        XCTAssertLessThan(top, mid)
        XCTAssertEqual(top, 0.251, accuracy: 0.001, "100% 에서 -12dB")
        XCTAssertEqual(ClickSoundPlayer.mediaVolumeGain(outputVolume: .nan), 1)
    }

    private func peakAndLength(_ url: URL) throws -> (Float, AVAudioFramePosition) {
        let file = try AVAudioFile(forReading: url)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        return ((0..<Int(buffer.frameLength)).map { abs(samples[$0]) }.max() ?? 0, file.length)
    }
}
