import SwiftUI

/// 설정 화면 카탈로그 — 검색(`SettingsMainView`)과 증상 라우터(`HelpView`)가 공유한다.
///
/// **왜 필요한가**: 앱스토어 리뷰 7건 중 5건이 "기능이 없다"가 아니라 **있는 기능을
/// 찾지 못한** 경우였다. 사용자는 "진입앵글", "지구봉", "글자 힌트"라고 말하는데
/// 앱은 "섹터 각도", "키보드 전환 키", "보조 매핑 힌트"라고 부른다. IA 를 아무리 잘
/// 짜도 이 어휘 다리가 없으면 같은 리뷰가 반복된다.
///
/// 그래서 `keywords` 에는 **앱 용어가 아니라 사용자가 실제로 쓴 말**을 넣는다.
/// 리뷰에서 관찰된 표현은 주석으로 출처를 남겨 뒀다 — 지우지 말 것.
enum SettingsDestination: String, Hashable, CaseIterable {
    case layout, size, gesture, gestureTest, longPress, backspace, inputBehavior
    case appearance, feedback, abbreviation, debugBoard

    /// 탐색 경로 표시용. 검색 결과에서 "어디에 있는 설정인지"를 알려준다.
    var breadcrumb: String {
        switch self {
        case .layout, .size, .gesture, .gestureTest, .longPress, .backspace, .inputBehavior, .abbreviation:
            return "설정 › 키보드"
        case .appearance, .feedback:
            return "설정 › 모양 · 소리"
        case .debugBoard:
            return "설정 › 기록 · 제보"
        }
    }

    @ViewBuilder
    var view: some View {
        switch self {
        case .layout: LayoutCustomizationView()
        case .size: KeyboardSizeSettingsView()
        case .gesture: GestureSettingsView()
        case .gestureTest: GestureTestView()
        case .longPress: LongPressSettingsView()
        case .backspace: BackspaceSettingsView()
        case .inputBehavior: InputBehaviorSettingsView()
        case .appearance: AppearanceSettingsView()
        case .feedback: FeedbackSettingsView()
        case .abbreviation: AbbreviationSettingsView()
        case .debugBoard: DebugBoardView()
        }
    }
}

/// 검색 가능한 설정 항목 하나.
struct SettingsEntry: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let destination: SettingsDestination
    /// 사용자 어휘를 포함한 검색어. 제목에 없는 말로도 찾을 수 있어야 한다.
    let keywords: [String]

    /// **알려진 한계 — 버그 아님**: 한글을 타이핑하는 중에는 질의가 아직 조합 중인
    /// 자모(`ㄱ` → `ㄱㅏ` → `가`)라, 완성된 음절이 되기 전까지 `contains` 가 걸리지
    /// 않아 결과가 비어 보인다. 음절이 완성되는 순간 정상적으로 나온다.
    /// 초성 검색(`ㄱㄷ` → `각도`)은 별도 기능이며 여기에 없다.
    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return false }
        if title.lowercased().contains(q) { return true }
        if destination.breadcrumb.lowercased().contains(q) { return true }
        return keywords.contains { $0.lowercased().contains(q) }
    }
}

/// "이럴 때 어떻게 하나요" — 증상으로 설정을 찾는 항목.
struct SettingsSymptom: Identifiable {
    let id = UUID()
    /// 사용자가 겪는 현상을 사용자 말로. 기능 이름을 쓰면 안 된다.
    let symptom: String
    /// 무엇을 조절하면 되는지 한 줄.
    let remedy: String
    let icon: String
    let destination: SettingsDestination
}

enum SettingsCatalog {

    /// 검색 인덱스.
    static let entries: [SettingsEntry] = [
        SettingsEntry(
            title: "긋기 각도",
            icon: "angle",
            destination: .gesture,
            // "진입앵글" — 리뷰에서 실제로 쓰인 표현.
            keywords: ["진입앵글", "앵글", "각도", "방향", "섹터", "오타", "잘못", "인식", "기울",
                       "6방향", "육방향", "60도", "오른손", "왼손", "프리셋"]
        ),
        SettingsEntry(
            title: "긋기 길이",
            icon: "ruler",
            destination: .gesture,
            keywords: ["길이", "짧게", "길게", "거리", "임계", "민감", "인식"]
        ),
        SettingsEntry(
            title: "복합모음 입력 방식",
            icon: "character.textbox",
            destination: .gesture,
            keywords: ["순정", "모아키", "복합모음", "대각선", "확장", "ㅘ", "ㅝ", "와", "워", "ㅐ", "ㅔ", "ㅢ", "애", "에", "의", "왕복"]
        ),
        SettingsEntry(
            title: "복합모음 경로",
            icon: "arrow.turn.right.up",
            destination: .gesture,
            // "모가 뫄로 찍힌다" 갈래 (이슈 #29).
            keywords: ["복합모음", "경로", "직각", "세로", "왕복", "ㅘ", "ㅝ", "ㅙ", "ㅞ", "와", "워", "뫄", "봐", "모", "오"]
        ),
        SettingsEntry(
            title: "멀티스트로크 민감도",
            icon: "scribble.variable",
            destination: .gesture,
            // "빨리 치면 안 나온다" 갈래.
            keywords: ["민감도", "멀티스트로크", "빨리", "속도", "ㅛ", "ㅠ", "ㅢ", "안나옴", "인식안됨"]
        ),
        SettingsEntry(
            title: "제스처 미리보기",
            icon: "text.bubble",
            destination: .gesture,
            // 앱스토어 리뷰 "옛 모아키의 글자·모음 팝업" (2026-11) — 조합될 글자도 보여 준다.
            keywords: ["미리보기", "팝업", "모음", "글자", "표시", "말풍선", "방향"]
        ),
        SettingsEntry(
            title: "긋기 테스트",
            icon: "hand.draw",
            destination: .gestureTest,
            keywords: ["테스트", "연습", "확인", "실시간", "미리보기"]
        ),
        SettingsEntry(
            title: "키보드 높이",
            icon: "arrow.up.and.down",
            destination: .size,
            keywords: ["높이", "크기", "크다", "작다", "세로", "줄이", "키우"]
        ),
        SettingsEntry(
            title: "하단 여백 (홈 인디케이터 피하기)",
            icon: "iphone.gen3",
            destination: .size,
            // "홈버튼", "홈바" — 사용자는 홈 인디케이터를 이렇게 부른다.
            keywords: ["하단", "아래", "여백", "홈", "홈바", "홈버튼", "홈인디케이터",
                       "스페이스", "띄어쓰기", "나가짐", "홈화면", "튕김", "제스처"]
        ),
        SettingsEntry(
            title: "한손 모드 (키보드 위치)",
            icon: "keyboard.onehanded.right",
            destination: .size,
            keywords: ["한손", "한 손", "한손모드", "왼쪽", "오른쪽", "가운데", "여백", "좌우 여백", "양옆", "축소", "작게", "좁게", "큰폰", "프로맥스"]
        ),
        SettingsEntry(
            title: "키보드 전환 (지구본) 키",
            icon: "globe",
            destination: .size,
            // "지구봉" — 리뷰 오타 표기까지 포함해 둔다.
            keywords: ["지구본", "지구봉", "전환", "키보드바꾸", "다른키보드", "영어키보드", "globe"]
        ),
        SettingsEntry(
            title: "키보드 내림 키",
            icon: "keyboard.chevron.compact.down",
            destination: .size,
            // 이슈 #51 — 아이패드 제보 "키보드를 내릴 수가 없어요".
            keywords: ["내림", "내리", "내려", "숨기", "숨김", "닫기", "닫아", "감추", "dismiss", "아이패드"]
        ),
        SettingsEntry(
            title: "엔터 키 좁게",
            icon: "return",
            destination: .size,
            // 앱스토어 리뷰 "엔터키가 너무 커요" (2026-11).
            keywords: ["엔터", "리턴", "return", "줄바꿈", "스페이스", "스페이스바", "넓게", "좁게"]
        ),
        SettingsEntry(
            title: "좌우 끝 키 폭",
            icon: "arrow.left.and.right",
            destination: .layout,
            keywords: ["폭", "너비", "여백", "좌우", "가로", "넓", "좁"]
        ),
        SettingsEntry(
            title: "키 배치 (레이아웃)",
            icon: "rectangle.3.group",
            destination: .layout,
            keywords: ["레이아웃", "배치", "모던", "클래식", "확장형", "백스페이스위치", "숫자패드"]
        ),
        SettingsEntry(
            // 모음 키는 클래식(스페이스 옆)·확장형(우측 컬럼)에만 있다. 모던은
            // ㅣ/ㅡ/ㆍ 가 이미 자판에 있어 이 설정이 노출되지 않으므로, 검색
            // 결과 제목에서 적용 범위를 먼저 알려 헛걸음을 막는다.
            title: "모음 키 동작 (클래식·확장형)",
            icon: "character.textbox",
            destination: .layout,
            keywords: ["모음키", "모음", "순정", "삼성", "모아키", "천지인", "ㆍ", "아래아", "ㅣ", "ㅡ", "8방향", "스와이프"]
        ),
        SettingsEntry(
            title: "4방향 전용 모드",
            icon: "arrow.up.arrow.down",
            destination: .layout,
            keywords: ["4방향", "사방향", "대각선끄기", "상하좌우", "간단"]
        ),
        SettingsEntry(
            title: "특수문자 키",
            icon: "textformat.123",
            destination: .layout,
            keywords: ["특수문자", "기호", "123", "숫자", "괄호", "슬롯"]
        ),
        SettingsEntry(
            title: "키 힌트 표시",
            icon: "textformat.size.smaller",
            destination: .longPress,
            // "키에 작은 글자가 보인다" 갈래.
            keywords: ["힌트", "작은글자", "글자지우", "숫자표시", "안보이게", "깔끔"]
        ),
        SettingsEntry(
            title: "롱프레스 키 매핑",
            icon: "hand.tap",
            destination: .longPress,
            keywords: ["롱프레스", "길게", "꾹", "보조", "매핑", "팝업"]
        ),
        SettingsEntry(
            // 실기기 실측 D4: "자소"로 검색해도 제목에 그 말이 없어 결과를
            // 지나치기 쉬웠다 — 제목에 자소 단위 삭제를 드러낸다.
            title: "백스페이스 · 자소/글자/단어 삭제",
            icon: "delete.left",
            destination: .backspace,
            // "글자 단위" 갈래(앱스토어 리뷰: 모음만 지워진다, 자음까지 같이).
            keywords: ["백스페이스", "지우기", "삭제", "속도", "단어", "자소", "한자소", "낱자", "받침", "글자", "글자단위", "통째", "한번에", "자음", "모음만"]
        ),
        SettingsEntry(
            title: "입력 기록 보드",
            icon: "note.text",
            destination: .debugBoard,
            keywords: ["기록", "보드", "메모", "디버그", "실측", "오타기록", "테스트입력",
                       "제보", "신고", "버그", "리포트", "문의", "개발자", "메일", "보내기", "파일"]
        ),
        SettingsEntry(
            title: "스페이스 드래그 커서 이동",
            icon: "arrow.left.arrow.right",
            destination: .inputBehavior,
            keywords: ["커서", "스페이스", "드래그", "이동", "연속"]
        ),
        SettingsEntry(
            title: "단어 추천",
            icon: "text.word.spacing",
            destination: .inputBehavior,
            keywords: ["단어", "추천", "자동완성", "완성", "예측", "후보", "자동 완성"]
        ),
        SettingsEntry(
            title: "겹받침 오타 자동 교정",
            icon: "gearshape",
            destination: .inputBehavior,
            keywords: ["겹받침", "오타", "교정", "자동교정"]
        ),
        SettingsEntry(
            title: "괄호 자동 닫기 · 더블 스페이스 마침표",
            icon: "gearshape",
            destination: .inputBehavior,
            keywords: ["괄호", "자동", "마침표", "더블스페이스", "온점"]
        ),
        SettingsEntry(
            title: "괄호 입력 후 글자 자판으로",
            icon: "parentheses",
            destination: .inputBehavior,
            // 앱스토어 리뷰 "() 입력후 자동으로 한글/영문 자판으로" (2026-11).
            keywords: ["괄호", "복귀", "돌아가", "기호", "특수문자", "자판", "전환", "한글로", "영문으로"]
        ),
        SettingsEntry(
            title: "영문 대문자 · 첫 글자 · 길게 눌러 대문자",
            icon: "textformat",
            destination: .inputBehavior,
            keywords: ["대문자", "영문", "영어", "첫글자", "시프트", "shift", "caps", "자동대문자", "길게", "꾹"]
        ),
        SettingsEntry(
            title: "테마 · 색상 · 배경 사진",
            icon: "paintbrush",
            destination: .appearance,
            keywords: ["테마", "색", "색상", "배경", "이미지", "사진", "다크", "밝기", "투명", "투명도", "진하기"]
        ),
        SettingsEntry(
            title: "키 글자 크기 · 굵기",
            icon: "textformat.size",
            destination: .appearance,
            keywords: ["글자", "글씨", "폰트", "크기", "크게", "작게", "굵기", "굵게", "얇게", "두껍게"]
        ),
        SettingsEntry(
            title: "키보드 배경 진하기 (투명)",
            icon: "square.dashed",
            destination: .appearance,
            keywords: ["투명", "반투명", "투명도", "배경", "비치"]
        ),
        SettingsEntry(
            title: "배경 사진 크기 · 맞춤",
            icon: "photo",
            destination: .appearance,
            // "키보드 배경 사진 크기 작게 안 됩니다" — 앱스토어 리뷰 (이슈 #39).
            // 크기는 줄이기만 한다(50~100%) — "확대" 같은 키우는 말은 넣지 않는다(리뷰 반영).
            keywords: ["배경", "사진", "이미지", "크기", "작게", "작아", "줄이", "줄여", "축소",
                       "잘림", "잘려", "자르기", "꽉", "채우기", "전체", "맞춤"]
        ),
        SettingsEntry(
            title: "소리 · 진동",
            icon: "waveform",
            destination: .feedback,
            keywords: ["소리", "사운드", "클릭", "진동", "햅틱", "무음", "끄기", "전체접근", "전체 접근", "권한", "안됨", "안울림",
                       "음량", "볼륨", "커스텀음", "기본음", "타자음", "타이핑",
                       "기계식", "청축", "적축", "무접점", "타자기", "키감", "찰칵", "ASMR", "크리미", "딥 토크", "팝", "저소음", "우드", "유리"]
        ),
        SettingsEntry(
            title: "단축어",
            icon: "text.badge.plus",
            destination: .abbreviation,
            keywords: ["단축어", "약어", "자동완성", "확장", "등록"]
        ),
        SettingsEntry(
            title: "iOS 텍스트 대치도 사용",
            icon: "text.insert",
            destination: .abbreviation,
            // 앱스토어 리뷰 "텍스트 대치를 연동하거나 불러올 수 있으면" (2026-10).
            keywords: ["텍스트 대치", "텍스트대치", "대치", "단축키", "iOS", "아이폰 설정", "불러오기", "연동"]
        ),
    ] + glassEntries

    /// 리퀴드 글래스는 쓸 수 있는 기기에서만 설정이 보인다 — 아니면 검색에도 나오지 않는다.
    private static var glassEntries: [SettingsEntry] {
        guard KeyboardSettings.supportsGlassKeys else { return [] }
        return [SettingsEntry(
            title: "리퀴드 글래스 키",
            icon: "drop",
            destination: .appearance,
            keywords: ["리퀴드", "글래스", "글라스", "유리", "liquid", "glass", "키 모양"]
        )]
    }

    /// 증상 라우터. 리뷰에서 실제로 관찰된 불만을 그대로 항목화했다.
    static let symptoms: [SettingsSymptom] = [
        SettingsSymptom(
            symptom: "오타가 잦아요",
            remedy: "긋기 각도와 길이를 손에 맞게 조절하세요",
            icon: "exclamationmark.triangle",
            destination: .gesture
        ),
        SettingsSymptom(
            symptom: "‘으’가 ‘워’로, ‘이’가 ‘와’로 바뀌어요",
            remedy: "복합모음 입력 방식을 ‘순정 모아키’로 두세요 (기본값)",
            icon: "character.textbox",
            destination: .gesture
        ),
        SettingsSymptom(
            symptom: "‘모’가 ‘뫄’로, ‘보’가 ‘봐’로 찍혀요",
            remedy: "복합모음 경로를 ‘세로 왕복만’으로 바꿔 보세요",
            icon: "arrow.turn.right.up",
            destination: .gesture
        ),
        SettingsSymptom(
            symptom: "빨리 치면 ㅛ·ㅠ·ㅢ 가 안 나와요",
            remedy: "멀티스트로크 민감도를 올려 보세요",
            icon: "hare",
            destination: .gesture
        ),
        SettingsSymptom(
            symptom: "글자를 지우면 자음만 남아요",
            remedy: "백스페이스 삭제 단위를 ‘글자 단위’로 바꿔 보세요",
            icon: "delete.left",
            destination: .backspace
        ),
        SettingsSymptom(
            symptom: "키에 작은 글자가 보여요",
            remedy: "키 힌트 표시를 끄면 사라집니다",
            icon: "textformat.size.smaller",
            destination: .longPress
        ),
        SettingsSymptom(
            symptom: "다른 키보드로 못 바꾸겠어요",
            remedy: "최신 아이폰은 키보드 아래 지구본 바, 아이패드·홈 버튼 아이폰은 기능 행 왼쪽 지구본 키로 바꿉니다",
            icon: "globe",
            destination: .size
        ),
        SettingsSymptom(
            symptom: "진동이 안 와요",
            remedy: "iOS 의 ‘전체 접근 허용’이 꺼져 있으면 울리지 않습니다 — 소리 · 진동에서 상태를 확인하세요",
            icon: "iphone.radiowaves.left.and.right",
            destination: .feedback
        ),
        SettingsSymptom(
            symptom: "키 소리가 너무 작아요",
            remedy: "키 클릭 사운드에서 커스텀음을 고르면 음량을 조절할 수 있습니다 (‘전체 접근 허용’ 필요)",
            icon: "speaker.wave.2",
            destination: .feedback
        ),
        SettingsSymptom(
            symptom: "스페이스바를 누르다 홈 화면으로 나가요",
            remedy: "하단 여백을 늘려 홈 제스처 구역을 비우세요",
            icon: "iphone.gen3",
            destination: .size
        ),
        SettingsSymptom(
            symptom: "키보드가 너무 크거나 작아요",
            remedy: "키보드 높이를 85%~135%로 조절할 수 있습니다",
            icon: "arrow.up.and.down",
            destination: .size
        ),
        SettingsSymptom(
            // 앱스토어 리뷰 "키보드 배경 사진 크기 작게 안 됩니다" (이슈 #39).
            // 리뷰 반영: 자르기 화면이 사진을 고정 비율 375:260 으로 자르므로 ‘전체 보이기’가 되살리는
            // 건 키보드 폭·높이 차이로 **더** 잘린 가장자리뿐이다(키보드가 마침 375:260 이면 꽉 채우기와
            // 같고, 440pt 폰 기본 높이면 사진 높이의 ~15%). 자를 때 뺀 부분은 사진을 다시 골라야 한다.
            symptom: "배경 사진이 잘리거나 너무 크게 나와요",
            remedy: "크면 ‘사진 크기’를 줄이고, 고를 때 자른 범위보다 더 잘리면 ‘전체 보이기’를 고르세요 — 자를 때 뺀 부분은 사진을 다시 골라야 보입니다",
            icon: "photo",
            destination: .appearance
        ),
        SettingsSymptom(
            symptom: "특수문자를 바꾸고 싶어요",
            remedy: "레이아웃에서 특수키 슬롯을 편집하세요",
            icon: "textformat.123",
            destination: .layout
        ),
        SettingsSymptom(
            symptom: "긋기가 잘 되는지 확인하고 싶어요",
            remedy: "긋기 테스트에서 실시간으로 볼 수 있습니다",
            icon: "hand.draw",
            destination: .gestureTest
        ),
        SettingsSymptom(
            // 이슈 #51. 목록 끝에 둔다 — UI 테스트의 tap 헬퍼는 스크롤하지 않아 중간에 넣으면 아래 항목이 화면 밖으로 밀린다.
            symptom: "키보드를 내릴 수 없어요",
            remedy: "‘키보드 내림 키’를 켜면 기능 행 맨 오른쪽에 내리는 키가 생깁니다",
            icon: "keyboard.chevron.compact.down",
            destination: .size
        ),
    ]

    static func search(_ query: String) -> [SettingsEntry] {
        entries.filter { $0.matches(query) }
    }
}
