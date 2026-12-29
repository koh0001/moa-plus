import Combine
import Foundation

/// 실기기 실측용 입력 기록 보드.
///
/// v2.0 실기기 테스트 피드백: "메모장처럼 빈 보드에 입력하고 입력값들을 저장할 수
/// 있는 기능이 있으면 좋겠다" — 메모 앱을 오가며 오타 사례를 옮겨 적는 대신,
/// 앱 안에서 모아+ 키보드로 바로 입력하고 사례를 남긴다. 저장된 기록은 이 기기의
/// 앱 로컬(UserDefaults)에만 남고 어디에도 전송되지 않는다.
struct DebugBoardEntry: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let text: String
    /// 개발자에게 보낸 시각. 옵셔널이라야 이 필드가 없던 옛 기록도 읽힌다.
    var sentAt: Date? = nil
}

/// 한 번에 보내는 리포트. 담긴 기록의 id 를 함께 들고 있어, 실제로 보낸 것만 "보냄" 으로 표시한다.
struct DebugReport: Identifiable {
    let id = UUID()
    let fileName: String
    let data: Data
    let entryIDs: Set<UUID>

    /// 공유 시트는 파일 주소가 있어야 이름 있는 첨부로 넘긴다. 입력한 글이 담기므로 이전 파일은 남기지 않는다.
    func writeTemporaryFile() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("DebugReport", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(fileName)
        try data.write(to: url)
        return url
    }
}

final class DebugBoardStore: ObservableObject {
    @Published private(set) var entries: [DebugBoardEntry] = []

    private static let storageKey = "debugBoardEntries"
    /// 오래된 기록부터 밀어내는 상한 — 실측 세션 수십 회 분량이면 충분하다.
    private static let maxEntries = 300

    private let defaults: UserDefaults
    /// 이 화면을 연 뒤에 저장한 기록. 예전 기록과 나눠 보여 준다.
    private var newEntryIDs: Set<UUID> = []

    var newEntries: [DebugBoardEntry] { entries.filter { newEntryIDs.contains($0.id) } }
    var olderEntries: [DebugBoardEntry] { entries.filter { !newEntryIDs.contains($0.id) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    /// 실제로 저장됐으면 true — 화면은 이때만 "저장했습니다" 를 띄우고 입력을 비운다.
    func save(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let entry = DebugBoardEntry(id: UUID(), date: Date(), text: text)
        entries.insert(entry, at: 0)
        newEntryIDs.insert(entry.id)
        if entries.count > Self.maxEntries {
            entries.removeLast(entries.count - Self.maxEntries)
        }
        return persist()
    }

    func delete(ids: Set<UUID>) {
        entries.removeAll { ids.contains($0.id) }
        persist()
    }

    func markSent(_ ids: Set<UUID>, at date: Date = Date()) {
        for index in entries.indices where ids.contains(entries[index].id) {
            entries[index].sentAt = date
        }
        persist()
    }

    /// 지금 기록으로 만든 텍스트 파일. 저장한 기록이 없어도 설정 요약과 기기 정보는 담긴다.
    func makeReport(at date: Date = Date()) -> DebugReport {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return DebugReport(
            fileName: "moaplus-report-\(formatter.string(from: date)).txt",
            // BOM 이 없으면 한글을 깨뜨려 여는 뷰어가 있다.
            data: Data(("\u{FEFF}" + developerReport).utf8),
            entryIDs: Set(entries.map(\.id)))
    }

    /// 전체 기록을 공유 시트로 내보낼 때 쓰는 마크다운 텍스트.
    var exportText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return entries.reversed().map { entry in
            "[\(formatter.string(from: entry.date))]\n\(entry.text)"
        }.joined(separator: "\n\n---\n\n")
    }

    /// 개발자 전송용 리포트 — 기록 + 오타 분석에 필요한 맥락(긋기 설정 요약,
    /// 앱/기기 정보)을 한 덩어리로 묶는다. 임계값 튜닝은 사용자의 설정 상태를
    /// 모르면 판독이 안 되기 때문에 리포트에 반드시 동봉한다.
    /// `.unknown` 은 "아직 안 씀" 과 "꺼져 있어 기록이 못 옴" 을 구분하지 못한다 —
    /// 키보드를 써 봤는데도 이 값이면 전체 접근이 꺼진 것이다 (App Group 미접근).
    private var fullAccessLine: String {
        switch KeyboardSettings.shared.fullAccessStatus {
        case .granted: return "ON"
        case .denied:  return "OFF (익스텐션 관측)"
        case .unknown: return "기록 없음 — 키보드를 아직 안 썼거나, 전체 접근이 꺼져 있어 기록이 앱에 못 옴"
        }
    }

    var developerReport: String {
        let s = KeyboardSettings.shared
        let g = s.gestureSettings
        let settingsSummary = """
        [설정 요약]
        긋기: 프리셋 \(g.swipeProfile.mode.rawValue) / 길이 \(g.swipeProfile.swipeLength.displayName) / 4방향 \(g.swipeProfile.fourWayMode ? "ON" : "OFF")
        멀티스트로크 민감도: \(g.multiStrokeTurnSensitivity) / 복합모음: \(s.consonantDiagonalDerivationEnabled ? "확장(대각선 진입)" : "순정 모아키") / 경로: \(g.compoundVowelPath == .verticalOnly ? "세로 왕복만" : "직각+세로 왕복")
        반전 임계 비율: \(g.reversalThresholdRatio) / 방향 전환 임계: \(g.directionChangeThreshold)
        높이 배율: \(s.keyboardHeightScale) / 사이드 키 폭: \(s.sideKeyWidthRatio)
        하단 여백: 자동 \(s.keyboardAutoBottomInsetEnabled ? "ON" : "OFF") / 추가 \(Int(s.keyboardExtraBottomInset))pt
        백스페이스: \(s.backspaceDeletesWholeSyllable ? "글자 단위" : "자소 단위") / 단어 삭제 \(s.wordDeleteEnabled ? "ON" : "OFF")
        롱프레스 딜레이: \(s.longPressDelay)초
        키보드 실측: \(s.keyboardGeometryDiagnostic ?? "(키보드를 한 번도 띄우지 않음)")
        조기 터치: \(s.earlyTouchDiagnostic ?? "(기록 없음)")
        조기 터치 (마지막 지연 기록): \(s.earlyTouchDelayedDiagnostic ?? "(없음)")
        자동 대문자: \(s.autoCapitalizeDiagnostic ?? "(아직 판정한 적 없음)")
        괄호 후 글자 자판: \(s.bracketReturnDiagnostic ?? "(기호 자판에서 괄호를 친 적 없음)")
        텍스트 대치: \(s.textReplacementDiagnostic ?? "(키보드가 아직 확인하지 않음)")
        전체 접근: \(fullAccessLine)
        레이아웃: slotA \(s.layoutCustomization.slotA.rawValue) / slotB \(s.layoutCustomization.slotB.rawValue) / 모음키 \(s.layoutCustomization.vowelKeyBehavior.rawValue)
        """
        let records = entries.isEmpty ? "(저장된 기록 없음)" : exportText
        let gestureLog = GestureDebugLog.recentLines()
        let gestureSection = gestureLog.isEmpty
            ? "(제스처 상세 기록 없음)"
            : gestureLog.joined(separator: "\n")
        return """
        [입력 기록]
        \(records)

        [제스처 상세 로그 (최근 \(gestureLog.count)건)]
        \(gestureSection)

        \(settingsSummary)
        \(FeedbackContext.defaultBody())
        """
    }

    private func load() {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([DebugBoardEntry].self, from: data) else { return }
        entries = decoded
    }

    @discardableResult
    private func persist() -> Bool {
        guard let data = try? JSONEncoder().encode(entries) else { return false }
        defaults.set(data, forKey: Self.storageKey)
        return true
    }
}
