import SwiftUI

struct ContentView: View {
    private let deepBlue = Color(red: 0.10, green: 0.10, blue: 0.18)
    private let accentBlue = Color(red: 0.26, green: 0.38, blue: 0.93)

    @State private var showFirstLaunchModal = false
    @State private var showWhatsNewModal = false
    @State private var isWinter = Self.isWinterNow
    @State private var isHomeVisible = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ZStack {
                // 겨울에는 라이트 모드에서도 밤하늘 — 밝은 배경에서는 눈도 흰 글자도 묻힌다.
                if isWinter {
                    Color.black.ignoresSafeArea()
                }

                LinearGradient(
                    colors: [deepBlue, accentBlue.opacity(0.3)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if isWinter {
                    SnowfallView(isPaused: reduceMotion || !isHomeVisible || scenePhase != .active)
                        .ignoresSafeArea()
                }

                VStack(spacing: 0) {
                    Spacer()

                    // Hero
                    VStack(spacing: 10) {
                        Image("AppIconImage")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 100, height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: 22))
                            .shadow(color: accentBlue.opacity(0.4), radius: 12, y: 4)
                            .snowCapped(isWinter, seed: 1, cornerRadius: 22)

                        Text("모아+")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(.white)

                        Text("손끝으로 완성하는 한글")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.85))

                        // 문의 메일·개발자 리포트의 "앱: 모아+ v2.2.3 (25)" 와 같은 형식 —
                        // 사용자가 업데이트가 적용됐는지 홈에서 바로 확인할 수 있게.
                        Text("v\(Self.appVersion) (\(Self.buildNumber))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundColor(.white.opacity(0.6))
                            .accessibilityLabel("버전 \(Self.appVersion), 빌드 \(Self.buildNumber)")
                    }

                    Spacer()

                    // Status card
                    KeyboardStatusCard(accentColor: accentBlue)
                        .snowCapped(isWinter, seed: 2, cornerRadius: 14)
                        .padding(.horizontal, 24)

                    Spacer()

                    // Actions
                    VStack(spacing: 12) {
                        NavigationLink(destination: TutorialContainerView()) {
                            Label("제스처 연습하기", systemImage: "hand.draw")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(accentBlue)
                                )
                                .snowCapped(isWinter, seed: 3, cornerRadius: 12)
                        }

                        NavigationLink(destination: TypingPracticeListView()) {
                            Label("자판 연습", systemImage: "keyboard")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(.white.opacity(0.18))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(.white.opacity(0.25), lineWidth: 1)
                                        )
                                )
                                .snowCapped(isWinter, seed: 4, cornerRadius: 12)
                        }

                        NavigationLink(destination: SettingsMainView()) {
                            Label("모아키 설정", systemImage: "slider.horizontal.3")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(.white.opacity(0.25))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(.white.opacity(0.3), lineWidth: 1)
                                        )
                                )
                                .snowCapped(isWinter, seed: 5, cornerRadius: 12)
                        }

                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            // 다른 화면으로 들어가 있는 동안에는 눈을 그리지 않는다.
            .onAppear { isHomeVisible = true }
            .onDisappear { isHomeVisible = false }
        }
        // 앱을 켜 둔 채 계절이 바뀌어도 돌아올 때 맞춰진다.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { isWinter = Self.isWinterNow }
        }
        .onAppear {
            // UI 테스트에서는 모달을 아예 띄우지 않는다. 시트가 홈 화면을 덮으면
            // "모아키 설정" 버튼이 hittable 하지 않아 **어떤 화면에도 도달할 수 없고**,
            // CI 는 항상 깨끗한 시뮬레이터라 이 실패가 결정적으로 재현된다.
            // (버전을 올릴 때마다 What's New 조건까지 켜져 기존 상태에서도 뜬다.)
            guard !Self.isUITesting else { return }

            let settings = KeyboardSettings.shared
            if !settings.firstLaunchModalShown {
                // 신규 사용자: 레이아웃 선택 모달만 보여주고, "새로운 기능" 모달은
                // 건너뛴다(이미 모든 기능이 처음이므로). lastSeen 을 현재 버전으로
                // 미리 기록해 다음 실행에서도 What's New 가 뜨지 않게 한다.
                if settings.lastSeenWhatsNewVersion != Self.appVersion {
                    settings.lastSeenWhatsNewVersion = Self.appVersion
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showFirstLaunchModal = true
                }
            } else if settings.lastSeenWhatsNewVersion != Self.appVersion {
                // 업데이트한 기존 사용자: "새로운 기능" 모달을 1회 표시.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showWhatsNewModal = true
                }
            }
        }
        .sheet(isPresented: $showFirstLaunchModal) {
            FirstLaunchLayoutModalView()
        }
        .sheet(isPresented: $showWhatsNewModal) {
            NewFeaturesModalView()
        }
    }

    /// UI 테스트가 넘기는 실행 인자. 프로덕션 실행 경로에는 영향이 없다 —
    /// 인자가 없으면 항상 `false`.
    static let uiTestingLaunchArgument = "-uiTesting"

    private static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains(uiTestingLaunchArgument)
    }

    /// UI 테스트는 날짜에 따라 결과가 달라지면 안 되므로 `-winterHome` 을 넘길 때만 겨울 화면이다.
    private static var isWinterNow: Bool {
        isUITesting
            ? ProcessInfo.processInfo.arguments.contains("-winterHome")
            : WinterSeason.isActive(on: Date())
    }

    /// 현재 앱 버전. `NewFeaturesModalView.appVersion` 과 같은 값을 써야 모달이
    /// 닫힌 뒤 재표시되지 않는다.
    private static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.7.2"
    }

    private static var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
    }
}

// MARK: - Keyboard Status Card

struct KeyboardStatusCard: View {
    var accentColor: Color = .accentColor

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(accentColor)
                Text("키보드 활성화")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                stepRow(num: 1, text: "설정 → 일반 → 키보드 → 새 키보드 추가")
                stepRow(num: 2, text: "목록에서 '모아+' 선택")
                stepRow(num: 3, text: "🌐 버튼으로 키보드 전환")
                // 4단계는 조건 없이 항상 보여 준다. 전체 접근이 꺼진 키보드는 App Group
                // 자체를 못 써서(Apple: "No shared container with containing app") 앱이
                // 그 상태를 알아낼 길이 없고, 꺼져 있으면 진동뿐 아니라 이 앱에서 바꾼
                // 설정이 키보드에 전달되지 않는다 (앱스토어 리뷰: 진동 안 됨 · 테마 미적용).
                stepRow(num: 4, text: "'전체 접근 허용' 켜기 — 진동과 앱 설정 반영에 필요합니다")
            }

            Button(action: openSettings) {
                HStack {
                    Image(systemName: "gear")
                    Text("iOS 설정 열기")
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(accentColor.opacity(0.5))
                )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(.white.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(.white.opacity(0.15), lineWidth: 0.5)
        )
    }

    private func stepRow(num: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(num)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(accentColor.opacity(0.7)))
            Text(text)
                .font(.caption)
                .foregroundColor(.white.opacity(0.8))
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

#Preview {
    ContentView()
}
