import SwiftUI

struct FeedbackSettingsView: View {
    @ObservedObject private var settings = KeyboardSettings.shared

    var body: some View {
        List {
            Section {
                Toggle("키 클릭 사운드", isOn: $settings.clickSoundEnabled)

                if settings.clickSoundEnabled {
                    Picker("소리", selection: $settings.customClickSoundEnabled) {
                        Text("기본음").tag(false)
                        Text("커스텀음").tag(true)
                    }
                    .pickerStyle(.segmented)

                    if settings.customClickSoundEnabled {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("음량")
                                Spacer()
                                Text("\(Int((settings.clickSoundVolume * 100).rounded()))%")
                                    .foregroundColor(.secondary)
                                    .monospacedDigit()
                            }
                            Slider(value: $settings.clickSoundVolume,
                                   in: KeyboardMetrics.clickSoundVolumeRange,
                                   step: 0.05)
                            .accessibilityLabel("커스텀음 음량")
                        }

                        Toggle("이어폰에서도 미디어 음량 따르기", isOn: $settings.customClickSoundHeadphonesUseMediaVolume)
                    }
                }
            } header: {
                Text("사운드")
            } footer: {
                if settings.clickSoundEnabled {
                    Text(settings.customClickSoundEnabled
                         ? "커스텀음은 소리를 고르고 음량을 조절할 수 있습니다. 스피커로 들을 때 크기는 미디어 음량을 따릅니다. 이어폰으로 들을 때는 무음 모드를 지키는 대신 소리가 작습니다. '이어폰에서도 미디어 음량 따르기'를 켜면 크게 나지만, 무음 모드에서도 이어폰으로는 소리가 납니다. '전체 접근 허용'이 꺼져 있으면 이 앱의 소리 설정이 키보드에 전달되지 않습니다."
                         : "기본음은 iOS 시스템 클릭 소리라 음량을 따로 조절할 수 없습니다. 다른 소리나 음량을 원하면 커스텀음을 고르세요.")
                }
            }
            // 소리 종류·음량을 바꾸면 바로 들려준다.
            // 음량은 onEditingChanged 가 아니라 값 변화로 — VoiceOver 조절은 편집 시작/끝을 알리지 않는다.
            .onChange(of: settings.customClickSoundEnabled) { playPreview() }
            .onChange(of: settings.clickSoundVolume) { playPreview() }
            .onChange(of: settings.customClickSoundHeadphonesUseMediaVolume) { playPreview() }

            if settings.clickSoundEnabled && settings.customClickSoundEnabled {
                Section {
                    soundRows(CustomClickSound.allCases.filter { $0.packFolder != nil })
                } header: {
                    Text("ASMR 타건음")
                } footer: {
                    Text("소리 이름을 누르면 미리 들을 수 있습니다. 스페이스, 삭제, 엔터는 각각 다른 소리가 납니다.")
                }

                Section("클래식") {
                    soundRows(CustomClickSound.allCases.filter { $0.packFolder == nil })
                }
            }

            Section {
                Toggle("햅틱 반응", isOn: $settings.themeSettings.hapticEnabled)

                if settings.themeSettings.hapticEnabled {
                    Picker("햅틱 강도", selection: $settings.themeSettings.hapticStrength) {
                        ForEach(HapticStrength.allCases, id: \.self) { strength in
                            Text(strength.displayName).tag(strength)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            } header: {
                Text("햅틱")
            } footer: {
                // iOS restricts UIImpactFeedbackGenerator inside keyboard
                // extensions unless Full Access is granted. The toggles
                // above stay user-controlled; this footer just explains
                // why vibration may be silent.
                if settings.themeSettings.hapticEnabled {
                    VStack(alignment: .leading, spacing: 6) {
                        // 앱은 전체 접근이 꺼졌는지 알 수 없다 — 꺼진 키보드는 App Group 을
                        // 못 쓰므로 익스텐션의 기록이 여기까지 오지 않는다. 그래서 상태
                        // 배너 대신 원인과 결과를 항상 적는다.
                        Text("진동이 느껴지지 않으면 대부분 '전체 접근 허용'이 꺼져 있는 경우입니다. iOS 는 이 권한이 없는 키보드의 진동을 막고, 이 앱에서 바꾼 설정도 키보드에 전달하지 않습니다.")
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label("iOS 키보드 설정 열기", systemImage: "arrow.up.right.square")
                                .font(.footnote)
                        }
                        Text("설정 → 일반 → 키보드 → 키보드 → 모아+ → '전체 접근 허용' 토글을 켜주세요. 켠 뒤 키보드를 다시 띄우면 바로 적용됩니다. 키 입력은 외부로 전송되지 않으며, 햅틱 진동·사운드·앱 설정 동기화를 위해서만 사용됩니다.")
                            .foregroundColor(.secondary)
                    }
                }
            }

            if settings.themeSettings.hapticEnabled {
                Section {
                    Toggle("탭", isOn: $settings.themeSettings.hapticOnTap)
                    Toggle("롱프레스 팝업", isOn: $settings.themeSettings.hapticOnLongPress)
                    Toggle("레이어 전환", isOn: $settings.themeSettings.hapticOnLayerSwitch)
                    Toggle("약어 확정", isOn: $settings.themeSettings.hapticOnAbbreviationConfirm)
                } header: {
                    Text("이벤트별 햅틱")
                } footer: {
                    Text("각 이벤트별로 햅틱 반응을 개별 설정할 수 있습니다.")
                }
            }

        }
        // 제목이 "반응"이면 "반응속도가 느리다"는 사용자를 사운드·햅틱 화면으로
        // 끌어들여 빈손으로 돌려보낸다. 설정 루트의 행 레이블과 맞춘다.
        .navigationTitle("소리 · 진동")
    }

    private func soundRows(_ sounds: [CustomClickSound]) -> some View {
        // 행을 누르면 고르고 바로 들려준다 — 이미 고른 소리를 다시 누르면 다시 듣기.
        ForEach(sounds, id: \.self) { sound in
            Button {
                settings.customClickSound = sound
                playPreview()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sound.displayName).foregroundColor(.primary)
                        Text(sound.detail).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    if settings.customClickSound == sound {
                        Image(systemName: "checkmark").foregroundColor(.accentColor)
                    }
                }
            }
            .accessibilityAddTraits(settings.customClickSound == sound ? .isSelected : [])
        }
    }

    /// 키보드와 같은 경로로 한 번 들려준다. 앱은 전체 접근과 무관하므로 고른 종류 그대로 낸다.
    private func playPreview() {
        // 앱에는 키보드의 viewWillAppear 같은 재준비 시점이 없다 — 한 번 실패해도 다음 미리듣기에서 다시 시도한다.
        let custom = settings.customClickSoundEnabled ? settings.customClickSound : nil
        let headphones = settings.customClickSoundHeadphonesUseMediaVolume
        if let custom { ClickSoundPlayer.shared.prepare(custom, volume: settings.clickSoundVolume, headphonesUseMediaVolume: headphones, preview: true) }
        ClickSoundPlayer.playKeyClick(custom: custom, volume: settings.clickSoundVolume, headphonesUseMediaVolume: headphones)
    }
}
