import SwiftUI
import MessageUI

struct DebugBoardView: View {
    @StateObject private var store = DebugBoardStore()
    @ObservedObject private var settings = KeyboardSettings.shared
    @State private var draft = ""
    @State private var gestureLogCount = GestureDebugLog.count
    @FocusState private var editorFocused: Bool
    @State private var justSaved = false
    @State private var mailReport: DebugReport?
    @State private var shareItem: ShareItem?
    /// 공유를 끝낸 기록. 보냈다고 확인해 줄 때만 "보냄" 으로 표시한다.
    @State private var sharedEntryIDs: Set<UUID>?
    @State private var showingFileError = false
    @State private var showingMailUnavailableAlert = false
    @State private var showingGitHubCopiedAlert = false

    /// AboutView 의 피드백 채널과 동일한 목적지.
    private static let supportEmail = "koh0001@outlook.kr"
    private static let newIssueURL = URL(string: "https://github.com/koh0001/moa-plus/issues/new")!

    private struct ShareItem: Identifiable {
        let report: DebugReport
        let url: URL
        var id: UUID { report.id }
    }

    private var draftIsBlank: Bool {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        List {
            Section {
                TextEditor(text: $draft)
                    .frame(minHeight: 140)
                    .focused($editorFocused)
                    // 실측 보드에서는 시스템 보정이 관찰을 오염시킨다 — 키보드가
                    // 실제로 출력한 글자를 그대로 봐야 오타 사례로 쓸 수 있다.
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("debugBoard.editor")
                    .onChange(of: draft) { _, new in
                        if !new.isEmpty { justSaved = false }
                    }
                HStack {
                    Button {
                        guard store.save(draft) else { return }
                        draft = ""
                        justSaved = true
                        AccessibilityNotification.Announcement("기록을 저장했습니다").post()
                    } label: {
                        Label("기록 저장", systemImage: "tray.and.arrow.down")
                    }
                    .disabled(draftIsBlank)
                    if justSaved {
                        Label {
                            Text("저장했습니다")
                        } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                        }
                        .font(.footnote)
                    }
                    Spacer()
                    Button("비우기", role: .destructive) {
                        draft = ""
                    }
                    .disabled(draft.isEmpty)
                }
                .buttonStyle(.borderless)
            } header: {
                Text("입력 보드")
            } footer: {
                Text("모아+ 키보드로 자유롭게 입력해 보세요. 오타가 나면 그대로 저장해 두면 나중에 사례로 대조할 수 있습니다. 기록은 이 기기에만 저장됩니다.")
            }

            entrySection("방금 저장한 기록", store.newEntries)

            Section {
                Toggle("제스처 상세 기록", isOn: $settings.gestureDebugLogEnabled)
                if gestureLogCount > 0 {
                    HStack {
                        Text("쌓인 계측")
                        Spacer()
                        Text("\(gestureLogCount)건")
                            .foregroundColor(.secondary)
                        Button("비우기", role: .destructive) {
                            GestureDebugLog.clear()
                            gestureLogCount = 0
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("제스처 상세 기록")
            } footer: {
                Text("키보드가 긋기마다 획별 방향·크기·각도(트림 전/후)와 결과 글자를 기록하고, 개발자 리포트에 함께 담습니다. 기록은 이 기기에만 남고(최근 200건 순환), 리포트를 직접 보낼 때만 전송됩니다.")
            }

            Section {
                Button {
                    if MFMailComposeViewController.canSendMail() {
                        mailReport = store.makeReport()
                    } else {
                        showingMailUnavailableAlert = true
                    }
                } label: {
                    Label("메일로 보내기", systemImage: "envelope")
                }
                Button {
                    shareReport()
                } label: {
                    Label("파일로 공유하기", systemImage: "square.and.arrow.up")
                }
                Button {
                    // GitHub 이슈 작성 폼은 본문을 URL 로 넘기면 길이 제한에
                    // 걸리기 쉽다 — 리포트를 클립보드에 복사해 두고 폼을 열어
                    // 붙여넣게 한다.
                    UIPasteboard.general.string = store.developerReport
                    showingGitHubCopiedAlert = true
                } label: {
                    Label("GitHub 이슈로 보내기", systemImage: "ladybug")
                }
            } header: {
                Text("개발자에게 보내기")
            } footer: {
                Text("저장된 기록 전체와 설정 요약, 앱·기기 정보를 텍스트 파일 하나로 만들어 보냅니다. 저장한 기록이 없어도 보낼 수 있습니다. 입력한 내용이 그대로 담기니 보내기 전에 확인하세요.")
            }

            entrySection("이전 기록", store.olderEntries)
        }
        .navigationTitle("입력 기록 보드")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { gestureLogCount = GestureDebugLog.count }
        .toolbar {
            if !store.entries.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: store.exportText) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(item: $mailReport) { report in
            MailComposeView(
                recipient: Self.supportEmail,
                subject: "[모아+] 입력 기록 리포트",
                body: "어떤 점이 불편했는지 적어 주세요. 자세한 기록은 첨부 파일에 있습니다.\n" + FeedbackContext.defaultBody(),
                attachment: (report.data, report.fileName),
                onFinish: { if $0 == .sent { store.markSent(report.entryIDs) } }
            )
            .ignoresSafeArea()
        }
        .sheet(item: $shareItem) { item in
            ReportShareSheet(url: item.url) {
                if !item.report.entryIDs.isEmpty { sharedEntryIDs = item.report.entryIDs }
            }
            .ignoresSafeArea()
        }
        .alert("개발자에게 보냈나요?", isPresented: Binding(
            get: { sharedEntryIDs != nil && shareItem == nil },
            set: { if !$0 { sharedEntryIDs = nil } }
        ), presenting: sharedEntryIDs) { ids in
            Button("보냄으로 표시") { store.markSent(ids) }
            Button("아니요", role: .cancel) {}
        } message: { _ in
            Text("보낸 기록에 ‘보냄’ 표시를 남깁니다. 복사하거나 파일로 저장만 했다면 ‘아니요’를 고르세요.")
        }
        .alert("파일을 만들지 못했습니다", isPresented: $showingFileError) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("기기의 저장 공간을 확인한 뒤 다시 시도해 주세요.")
        }
        .alert("메일을 보낼 수 없습니다", isPresented: $showingMailUnavailableAlert) {
            Button("확인", role: .cancel) {}
            Button("파일로 공유하기") { shareReport() }
        } message: {
            Text("이 기기에 메일 계정이 설정되어 있지 않습니다. 파일로 공유해 다른 메일 앱에서 \(Self.supportEmail) 으로 보내 주세요.")
        }
        .alert("리포트가 복사되었습니다", isPresented: $showingGitHubCopiedAlert) {
            Button("취소", role: .cancel) {}
            Button("GitHub 열기") { UIApplication.shared.open(Self.newIssueURL) }
        } message: {
            Text("이슈 작성 화면이 열리면 본문에 붙여넣기 하세요.")
        }
    }

    private func shareReport() {
        let report = store.makeReport()
        do {
            shareItem = ShareItem(report: report, url: try report.writeTemporaryFile())
        } catch {
            showingFileError = true
        }
    }

    @ViewBuilder
    private func entrySection(_ title: String, _ entries: [DebugBoardEntry]) -> some View {
        if !entries.isEmpty {
            Section {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.date, format: .dateTime.year().month().day().hour().minute().second())
                            Spacer()
                            if entry.sentAt != nil {
                                Label("보냄", systemImage: "paperplane.fill")
                            }
                        }
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        Text(entry.text)
                            .font(.body)
                            .textSelection(.enabled)
                    }
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = entry.text
                        } label: {
                            Label("복사", systemImage: "doc.on.doc")
                        }
                    }
                }
                .onDelete { offsets in store.delete(ids: Set(offsets.map { entries[$0].id })) }
            } header: {
                Text("\(title) \(entries.count)개")
            } footer: {
                Text("항목을 왼쪽으로 밀면 삭제됩니다.")
            }
        }
    }
}

/// 리포트 파일용 공유 시트. `ShareLink` 는 공유가 끝났는지 알려 주지 않는다.
/// 끝났다고 다 보낸 것은 아니라(메모 · 복사 · 파일에 저장) 부르는 쪽이 사용자에게 묻는다.
private struct ReportShareSheet: UIViewControllerRepresentable {
    let url: URL
    let onCompleted: () -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            if completed { onCompleted() }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

#Preview {
    NavigationStack {
        DebugBoardView()
    }
}
