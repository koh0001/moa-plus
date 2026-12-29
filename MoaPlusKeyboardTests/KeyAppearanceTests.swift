import SwiftUI
import XCTest
@testable import MoaPlusKeyboard

/// 키 글자 크기 · 굵기, 키보드 배경 진하기, 리퀴드 글래스 — 저장값과 렌더.
final class KeyAppearanceTests: XCTestCase {
    private let settings = KeyboardSettings.shared
    private var saved = ThemeSettings.default

    override func setUp() {
        super.setUp()
        saved = settings.themeSettings
        settings.themeSettings = .default
    }

    override func tearDown() {
        settings.themeSettings = saved
        super.tearDown()
    }

    /// v2.3.3 이하의 저장값에는 새 키가 없다 — 테마를 잃지 않고 새 필드만 기본값이어야 한다.
    func test_oldThemeKeepsValuesAndGetsDefaults() throws {
        let theme = try JSONDecoder().decode(ThemeSettings.self, from: Data(#"{"buttonTheme":"navy"}"#.utf8))
        XCTAssertEqual(theme.buttonTheme, .navy)
        XCTAssertEqual(theme.keyFontScale, 1)
        XCTAssertEqual(theme.keyFontWeight, .standard)
        XCTAssertEqual(theme.keyboardBackgroundOpacity, 1)
        XCTAssertFalse(theme.liquidGlassKeysEnabled)
    }

    func test_newFieldsRoundTripAndUnknownWeightFallsBack() throws {
        var theme = ThemeSettings()
        theme.keyFontScale = 1.2
        theme.keyFontWeight = .heavy
        theme.keyboardBackgroundOpacity = 0.3
        theme.setLiquidGlassKeys(true)
        XCTAssertEqual(try JSONDecoder().decode(ThemeSettings.self, from: JSONEncoder().encode(theme)), theme)

        let unknown = try JSONDecoder().decode(
            ThemeSettings.self, from: Data(#"{"buttonTheme":"navy","keyFontWeight":"future"}"#.utf8))
        XCTAssertEqual(unknown.buttonTheme, .navy)
        XCTAssertEqual(unknown.keyFontWeight, .standard)
    }

    func test_outOfRangeValuesAreClamped() {
        var theme = ThemeSettings()
        theme.keyFontScale = 9
        theme.keyboardBackgroundOpacity = -1
        XCTAssertEqual(theme.clampedKeyFontScale, ThemeSettings.keyFontScaleRange.upperBound)
        XCTAssertEqual(theme.clampedKeyboardBackgroundOpacity, 0)
        theme.keyFontScale = .nan
        theme.keyboardBackgroundOpacity = .nan
        XCTAssertEqual(theme.clampedKeyFontScale, 1)
        XCTAssertEqual(theme.clampedKeyboardBackgroundOpacity, 1)
    }

    func test_keyFontIsUnchangedByDefault() {
        XCTAssertEqual(settings.keyFont(size: 18, weight: .medium), .system(size: 18, weight: .medium))
        settings.themeSettings.keyFontScale = 1.25
        settings.themeSettings.keyFontWeight = .heavy
        XCTAssertEqual(settings.keyFont(size: 16, weight: .medium), .system(size: 20, weight: .heavy))
    }

    /// 어두운 키는 누르면 눈에 띄게 밝아지고 글자는 계속 읽힌다. 밝은 키는 넘겨받은 색 그대로다.
    func test_pressedKeyStandsOutOnDarkKeys() {
        func luminance(_ c: Color.Resolved) -> Float { 0.2126 * c.linearRed + 0.7152 * c.linearGreen + 0.0722 * c.linearBlue }
        func contrast(_ a: Color.Resolved, _ b: Color.Resolved) -> Float {
            let (x, y) = (luminance(a), luminance(b))
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        for scheme in [ColorScheme.light, .dark] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            for theme in ButtonTheme.allCases {
                for color in [theme.keyBackgroundColor, theme.functionKeyBackgroundColor] {
                    let base = color.resolve(in: environment)
                    let pressed = PressedKeyStyle(color: color, pressed: .red).resolve(in: environment).resolve(in: environment)
                    let glass = PressedKeyStyle(color: color, pressed: .red, onGlass: true).resolve(in: environment).resolve(in: environment)
                    XCTAssertEqual(glass, scheme == .light ? Color.red.resolve(in: environment) : pressed, "\(theme) \(scheme)")
                    if luminance(base) > 0.5 {
                        XCTAssertEqual(pressed, Color.red.resolve(in: environment), "\(theme) \(scheme)")
                    } else {
                        XCTAssertGreaterThan(contrast(pressed, base), 1.5, "\(theme) \(scheme)")
                        XCTAssertGreaterThan(contrast(pressed, theme.keyTextColor.resolve(in: environment)), 3, "\(theme) \(scheme)")
                    }
                }
            }
        }
    }

    func test_glassClearsBackgroundAndRestoresIt() {
        var theme = ThemeSettings()
        theme.setKeyboardBackgroundOpacity(0.6)
        theme.setLiquidGlassKeys(true)
        XCTAssertEqual(theme.keyboardBackgroundOpacity, 0)
        theme.setLiquidGlassKeys(true)
        theme.setLiquidGlassKeys(false)
        XCTAssertEqual(theme.keyboardBackgroundOpacity, 0.6)
    }

    func test_backgroundChosenWithGlassIsKept() {
        for chosen in [0, 0.3] {
            var theme = ThemeSettings()
            theme.setLiquidGlassKeys(true)
            theme.setKeyboardBackgroundOpacity(chosen)
            for enabled in [false, true, false] {
                theme.setLiquidGlassKeys(enabled)
                XCTAssertEqual(theme.keyboardBackgroundOpacity, chosen)
            }
        }
    }

    /// 이 기능 전에 글래스를 켜 둔 저장값 — 읽을 때도 끌 때도 배경을 바꾸지 않는다.
    func test_existingGlassUserKeepsBackground() throws {
        var theme = try JSONDecoder().decode(ThemeSettings.self, from: Data(
            #"{"liquidGlassKeysEnabled":true,"keyboardBackgroundOpacity":0.8}"#.utf8))
        XCTAssertEqual(theme.keyboardBackgroundOpacity, 0.8)
        theme.setLiquidGlassKeys(false)
        XCTAssertEqual(theme.keyboardBackgroundOpacity, 0.8)
    }

    func test_glassNeedsIOS26() {
        settings.themeSettings.liquidGlassKeysEnabled = true
        XCTAssertEqual(settings.usesGlassKeys, KeyboardSettings.supportsGlassKeys)
        if #unavailable(iOS 26.0) { XCTAssertFalse(settings.usesGlassKeys) }
    }

    func test_glassIsOffOnOldIPhones() {
        for old in ["iPhone12,1", "iPhone12,8", "iPhone13,4"] {
            XCTAssertTrue(KeyboardSettings.isTooSlowForGlass(machine: old), old)
        }
        for ok in ["iPhone14,5", "iPhone14,6", "iPhone17,1", "iPad13,1", "arm64"] {
            XCTAssertFalse(KeyboardSettings.isTooSlowForGlass(machine: ok), ok)
        }
    }

    /// 배경 진하기 0 이면 키 사이 틈이 실제로 투명하고, 기본값이면 불투명하다.
    @MainActor
    func test_backgroundOpacityReachesTheGapsBetweenKeys() throws {
        XCTAssertEqual(try cornerAlpha(), 255)
        settings.themeSettings.keyboardBackgroundOpacity = 0
        XCTAssertEqual(try cornerAlpha(), 0)
    }

    /// 가장 좁은 화면 · 가장 큰 글자. 글자가 키 밖으로 넘치는지 눈으로 본다.
    @MainActor
    func test_snapshot_largestText() throws {
        settings.themeSettings.keyFontScale = ThemeSettings.keyFontScaleRange.upperBound
        settings.themeSettings.keyFontWeight = .heavy
        let placement = (settings.keyboardPlacement, settings.oneHandedWidthRatio)
        defer { settings.keyboardPlacement = placement.0; settings.oneHandedWidthRatio = placement.1 }
        settings.oneHandedWidthRatio = KeyboardPlacement.widthRatioRange.lowerBound
        for side in [KeyboardPlacement.full, .left] {
            settings.keyboardPlacement = side
            for mode in [KeyboardMode.korean, .english, .symbolFromKorean] {
                let attachment = XCTAttachment(image: try render(mode))
                attachment.name = "largest-\(side.rawValue)-\(mode)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }

    @MainActor
    private func render(_ mode: KeyboardMode = .korean) throws -> UIImage {
        let viewModel = KeyboardViewModel()
        viewModel.canSwitchInputMode = true
        viewModel.keyboardMode = mode
        let renderer = ImageRenderer(content: KeyboardView(
            viewModel: viewModel, gestureState: viewModel.gestureState, popupState: viewModel.popupState,
            layoutOverride: (isPad: false, isLandscape: false)
        ).frame(width: 375, height: 260))
        renderer.scale = 2
        return try XCTUnwrap(renderer.uiImage)
    }

    /// 왼쪽 위 모서리 픽셀의 알파 — 키가 없는 바깥 여백이다.
    @MainActor
    private func cornerAlpha() throws -> UInt8 {
        let image = try XCTUnwrap(render().cgImage)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 1 - image.height, width: image.width, height: image.height))
        return pixel[3]
    }
}
