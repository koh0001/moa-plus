//
//  SettingsMainView.swift
//  MoaPlus
//

import SwiftUI

struct SettingsMainView: View {
    @ObservedObject private var settings = KeyboardSettings.shared
    @State private var searchText = ""

    private var results: [SettingsEntry] { SettingsCatalog.search(searchText) }
    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        List {
            if isSearching {
                searchResults
            } else {
                browseList
            }
        }
        // 설정이 11개 화면으로 늘면서, 기능의 앱 내부 명칭(멀티스트로크·섹터 각도·
        // 보조 매핑)을 모르면 도달할 방법이 없어졌다. 검색은 그 어휘 다리다 —
        // `SettingsCatalog` 가 "진입앵글"·"지구봉" 같은 사용자 어휘까지 받는다.
        .searchable(text: $searchText, placement: searchPlacement, prompt: "설정 검색 (예: 각도, 지구본, 힌트)")
        .navigationTitle("설정")
    }

    @ViewBuilder
    private var searchResults: some View {
        if results.isEmpty {
            Section {
                ContentUnavailableView(
                    "찾는 설정이 없습니다",
                    systemImage: "magnifyingglass",
                    description: Text("‘도움말 › 이럴 때 어떻게 하나요’에서 증상으로 찾아볼 수 있습니다.")
                )
            }
        } else {
            Section {
                ForEach(results) { entry in
                    NavigationLink(destination: entry.destination.view) {
                        HStack {
                            Label(entry.title, systemImage: entry.icon)
                            Spacer()
                            Text(entry.destination.breadcrumb)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            } header: {
                Text("검색 결과 \(results.count)개")
            }
        }
    }

    @ViewBuilder
    private var browseList: some View {
        Section {
            NavigationLink(destination: HelpView()) {
                Label("이럴 때 어떻게 하나요", systemImage: "questionmark.circle")
            }
        } footer: {
            Text("증상으로 설정을 찾습니다. 튜토리얼과 타이핑 연습도 여기 있습니다.")
        }

        Section("키보드") {
            row("레이아웃", "rectangle.3.group", .layout, detail: layoutSummary)
            row("크기 · 전환 키", "arrow.up.and.down.and.arrow.left.and.right", .size, detail: sizeSummary)
            row("제스처 (긋기)", "hand.draw", .gesture, detail: gestureSummary)
            row("롱프레스 (보조 매핑)", "hand.tap", .longPress)
            row("백스페이스", "delete.left", .backspace)
            row("입력 동작", "gearshape", .inputBehavior)
            row("단축어", "text.badge.plus", .abbreviation)
        }

        Section("모양 · 소리") {
            row("외형", "paintbrush", .appearance)
            row("소리 · 진동", "waveform", .feedback)
        }

        Section {
            row("입력 기록 보드", "note.text", .debugBoard)
        } header: {
            Text("기록 · 제보")
        } footer: {
            Text("오타 사례를 저장하고, 리포트를 파일로 만들어 개발자에게 보낼 수 있습니다.")
        }

        Section {
            NavigationLink(destination: AboutView()) {
                Label("앱 정보", systemImage: "info.circle")
            }
        }
    }

    /// 행 이름은 도착 화면 제목과 같게 둔다 — 다르면 잘못 들어온 줄 알고 되돌아간다.
    private func row(_ title: String, _ icon: String, _ destination: SettingsDestination,
                     detail: String? = nil) -> some View {
        NavigationLink(destination: destination.view) {
            HStack {
                Label(title, systemImage: icon)
                if let detail {
                    Spacer()
                    Text(detail).font(.caption).foregroundColor(.secondary)
                }
            }
        }
    }

    /// iOS 26 미만의 기본 위치는 목록을 끌어내려야 검색창이 보인다 — 늘 보이게 둔다.
    private var searchPlacement: SearchFieldPlacement {
        if #available(iOS 26.0, *) { return .automatic }
        return .navigationBarDrawer(displayMode: .always)
    }

    private var layoutSummary: String {
        let c = settings.layoutCustomization
        switch c.slotA {
        case .vowel: return c.slotABackspaceSwap ? "모던 (swap)" : "모던"
        case .classic11: return "클래식"
        case .fullPackage: return "확장형"
        }
    }

    private var sizeSummary: String {
        var parts = ["높이 \(Int(settings.keyboardHeightScale * 100))%"]
        let inset = KeyboardMetrics.resolvedBottomInset(
            autoEnabled: settings.keyboardAutoBottomInsetEnabled,
            deviceInset: DeviceSafeArea.bottomInset,
            extra: settings.keyboardExtraBottomInset)
        if inset > 0 { parts.append("여백 \(Int(inset))pt") }
        switch settings.keyboardPlacement {
        case .full: break
        case .center: parts.append("좌우 여백")
        case .left, .right: parts.append("한손 \(settings.keyboardPlacement.displayName)")
        }
        return parts.joined(separator: " · ")
    }

    private var gestureSummary: String {
        let p = settings.gestureSettings.swipeProfile
        let mode: String = {
            switch p.mode {
            case .right: return "오른손"
            case .left: return "왼손"
            case .both: return "양손"
            case .sixWayRight, .sixWayLeft: return "6방향"
            case .custom: return "커스텀"
            }
        }()
        return "\(mode) · \(p.swipeLength.displayName)"
    }
}

#Preview {
    NavigationStack {
        SettingsMainView()
    }
}
