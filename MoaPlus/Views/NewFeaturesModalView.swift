import SwiftUI

/// 업데이트한 기존 사용자에게 1회 표시되는 "새로운 기능" 모달.
/// `FirstLaunchLayoutModalView` 와 같은 sheet 톤(시스템 배경 + 카드)을 따른다.
/// 닫으면 현재 앱 버전을 `lastSeenWhatsNewVersion` 에 기록해 다음 실행부터는
/// 다시 뜨지 않는다. 트리거 분기는 `ContentView.onAppear` 에서 FirstLaunch
/// 모달과 배타적으로 처리한다(신규 사용자는 이 모달을 건너뜀).
struct NewFeaturesModalView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var settings = KeyboardSettings.shared

    fileprivate struct Feature: Identifiable {
        let id = UUID()
        let icon: String
        let tint: Color
        let title: String
        let detail: String
    }

    fileprivate struct FeatureGroup: Identifiable {
        let id = UUID()
        let title: String
        let features: [Feature]
    }

    /// v2.4.0 — 키 글자·배경 진하기·리퀴드 글래스(모두 기본값은 예전 모습), 리포트 파일로 보내기, 설정 메뉴 정리.
    /// 자리가 바뀐 메뉴는 업데이트만으로 달라지므로 어디로 갔는지 적는다.
    /// v2.3.3 — 커스텀 클릭음 5종 + 음량(기본 꺼짐 = 기본음). 켜는 경로와 전체 접근이 필요하다는 점을 적는다.
    /// v2.3.2 — 옛 키보드가 메모리에 남아 생기던 겹받침 순서 오타(이슈 #63)와 진동 중복(#64).
    /// v2.3.1 — 리뷰 요청 5개(엔터 키 좁게·괄호 후 글자 자판·가운데 배치·텍스트 대치·미리보기 글자). 모두 기본 꺼짐이라
    /// 켜는 경로를 적고, 미리보기를 켜 둔 사람은 모양이 바뀌므로 그 점을 적는다.
    /// v2.3.0 — 단어 추천(메일 제보, 기본 OFF) + iOS 26+ 단축어 후보 흐림 수정. 켜는 경로와, 켜면 키보드가 높아지고
    /// 전체 접근이 필요하다는 점을 적는다.
    /// v2.2.7 — 세로로 시작해 휘어 그은 대각선이 와·오·우·워 로 찍히던 오타(메일 제보). 완만하게 휘어 ㅘ 를
    /// 넣던 사람은 ㅣ 가 되므로 ㅘ 는 분명히 꺾으라고 적는다.
    /// v2.2.6 — 롱프레스 출력 반영(이슈 #37)·롱키 키 정체(#40)·진동 토글(#41), 배경 사진 맞춤·크기(#39),
    /// 휘어 그은 획 짧은 이어짐(메일 재제보), 세로 왕복 반복 시 요 유지(메일 제보), 비활성 대각선·4방향 회전(#42),
    /// 단축어 수정 즉시 반영. 요 유지는 ↑↓↑↓ 로 유를 넣던 사람에게 동작이 바뀌므로 유 입력 경로를 적는다.
    /// 레이어 전환 키 진동과 롱키 팝업 진동은 업데이트만으로 달라지므로 끄는 경로를 적는다.
    /// 키보드 내림 키(#51)는 아이패드에서 기본 켜짐이라 역시 끄는 경로를 적는다.
    /// v2.2.5 — 두 엄지 롤오버 오타(이슈 #31·#32), 한손 모드, iOS 18 지원(지구본 자동 표시), 세로 라인별 보정 끄기, 눌림 표시
    /// (앱스토어 리뷰 5건) + 다크 모드 버튼 색·테마 모드 적용(이슈 #30). 시스템 모드 사용자는
    /// 업데이트만으로 다크 모드 키 색이 바뀌므로 되돌리는 경로를 적는다. v2.2.4 — 휘어 그은 획
    /// 오타 수정, 오타 후보 자동 표시(메일 제보). v2.2.3 — iOS 27 하단 키 반응 지연 수정, 6방향
    /// 프리셋(메일 제보 2건). v2.2.2 — 백스페이스 삭제 단위(앱스토어 리뷰). v2.2.1 — 복합모음 경로
    /// 옵션(이슈 #29). 이전 릴리스 항목들은 뒤에 남겨 둔다.
    private let groups: [FeatureGroup] = [
        FeatureGroup(title: "내 손에 맞는 모양", features: [
            Feature(
                icon: "textformat.size",
                tint: .blue,
                title: "키 글자 크기와 굵기",
                detail: "설정 › 외형에서 키 글자를 80~125%로 조절하고 굵기를 고를 수 있습니다. 기본값은 지금 모습 그대로입니다."
            ),
            Feature(
                icon: "square.on.square.dashed",
                tint: .teal,
                title: "투명한 배경과 리퀴드 글래스 키",
                detail: "설정 › 외형에서 키보드 배경 진하기를 낮추면 뒤 화면이 흐리게 비칩니다. iOS 26 이상, 아이폰 13 이상에서는 '리퀴드 글래스 키'도 켤 수 있고, 켜면 배경도 투명해집니다."
            ),
        ]),
        FeatureGroup(title: "더 찾기 쉽고 편하게", features: [
            Feature(
                icon: "list.bullet",
                tint: .indigo,
                title: "설정 메뉴 정리",
                detail: "'키보드' 안에 있던 레이아웃 · 크기 · 제스처 같은 항목이 설정 첫 화면으로 나왔습니다. 저장해 둔 설정은 그대로입니다."
            ),
            Feature(
                icon: "paperplane",
                tint: .orange,
                title: "제보를 파일로 간편하게",
                detail: "설정 › 입력 기록 보드에서 리포트를 파일로 만들어 메일이나 공유로 보낼 수 있습니다. 저장한 기록과 보낸 기록도 구분됩니다."
            ),
        ]),
        FeatureGroup(title: "키 소리 고르기", features: [
            Feature(
                icon: "speaker.wave.2",
                tint: .purple,
                title: "커스텀 클릭음과 음량",
                detail: "설정 › 소리 · 진동에서 커스텀음을 고르면 청축 · 적축 · 무접점 · 노트북 · 타자기 소리와 음량을 정할 수 있습니다. 스피커로는 미디어 음량을 따르고 무음 모드에서는 나지 않습니다. 커스텀음은 '전체 접근 허용'이 필요합니다."
            ),
        ]),
        FeatureGroup(title: "오래 써도 정확하게", features: [
            Feature(
                icon: "hands.and.sparkles",
                tint: .blue,
                title: "빠르게 친 겹받침이 제대로",
                detail: "'없' · '앓' · '삶'처럼 겹받침을 양손으로 빠르게 치면 '엇ㅂ'처럼 순서가 뒤바뀌던 오타를 고쳤습니다."
            ),
            Feature(
                icon: "iphone.radiowaves.left.and.right",
                tint: .orange,
                title: "진동은 한 번만",
                detail: "기기를 오래 켜 두면 키 하나에 진동이 두세 번 울리던 문제를 고쳤습니다. 키보드를 열 때마다 메모리가 조금씩 쌓이던 문제도 함께 없앴습니다."
            ),
        ]),
        FeatureGroup(title: "새 설정 다섯 가지", features: [
            Feature(
                icon: "return",
                tint: .blue,
                title: "엔터 키 좁게",
                detail: "설정 › 키보드 › 크기 · 전환 키에서 켜면 ⏎ 키가 다른 키 한 칸 폭으로 줄고, 그만큼 스페이스바가 넓어집니다."
            ),
            Feature(
                icon: "parentheses",
                tint: .orange,
                title: "괄호 입력 후 글자 자판으로",
                detail: "설정 › 키보드 › 입력 동작에서 켜면 기호 자판(!#1)에서 괄호를 누른 뒤 바로 한글·영문 자판으로 돌아갑니다."
            ),
            Feature(
                icon: "rectangle.center.inset.filled",
                tint: .teal,
                title: "키보드를 가운데로",
                detail: "설정 › 키보드 › 크기 · 전환 키 › 키보드 위치에서 '가운데'를 고르면 양옆에 같은 여백을 두고, 폭은 같은 화면에서 조절합니다."
            ),
            Feature(
                icon: "text.insert",
                tint: .green,
                title: "iOS 텍스트 대치도 단축어로",
                detail: "설정 › 단축어에서 켜면 아이폰 설정 › 일반 › 키보드 › 텍스트 대치에 등록한 단축키도 모아+에서 펼쳐집니다. 같은 단축키가 있으면 모아+ 단축어가 먼저입니다."
            ),
            Feature(
                icon: "text.bubble",
                tint: .purple,
                title: "미리보기에 글자도 함께",
                detail: "긋기 설정의 '제스처 미리보기'를 켜면 모음과 함께 조합될 글자(예: 와 ㅘ)도 보여 줍니다. 이미 켜 두셨다면 업데이트 뒤 글자가 함께 보입니다."
            ),
        ]),
        FeatureGroup(title: "단어를 추천해 드려요", features: [
            Feature(
                icon: "text.word.spacing",
                tint: .indigo,
                title: "단어 추천",
                detail: "설정 › 키보드 › 입력 동작 › 단어 추천을 켜면 키보드 위 줄에 지금 치고 있는 단어의 완성 후보가 나옵니다. 후보를 누르면 그 단어와 띄어쓰기가 들어갑니다.\n\n기본은 꺼져 있고, 켜면 키보드가 후보 줄만큼 높아집니다. 앱 설정을 키보드에 전달하려면 전체 접근 허용이 필요합니다. 후보는 기기에 들어 있는 사전에서 찾으며, 입력하신 내용은 외부로 전송되지 않습니다."
            ),
            Feature(
                icon: "eye",
                tint: .orange,
                title: "단축어 후보가 또렷하게",
                detail: "iOS 26 이상에서 단축어 후보 글자가 흐리게 보이던 문제를 고쳤습니다."
            ),
        ]),
        FeatureGroup(title: "휘어 그은 대각선도 ㅣ · ㅡ 로", features: [
            Feature(
                icon: "arrow.up.right",
                tint: .teal,
                title: "대각선이 '와'로 찍히던 문제",
                detail: "자음에서 대각선(ㅣ · ㅡ)을 위나 아래로 가파르게 시작해 휘어 그으면 '와' · '오' · '우' · '워'로 찍히던 오타를 고쳤습니다. 이제 살짝 휘어도 대각선으로 읽습니다.\n\n'와'는 위로 그은 뒤 오른쪽으로 분명히 꺾어 그으세요. 완만하게 휘면 'ㅣ'로 읽힙니다."
            ),
        ]),
        FeatureGroup(title: "롱프레스가 설정대로 들어가요", features: [
            Feature(
                icon: "hand.tap",
                tint: .blue,
                title: "롱프레스 출력이 반영돼요",
                detail: "설정 › 키보드 › 롱프레스 (보조 매핑)에서 롱프레스 출력을 바꿔도 롱키를 그대로 떼면 원래 글자(ㅈ 은 7)가 들어가던 문제를 고쳤습니다. 이제 설정한 출력이 들어갑니다.\n\n후보 순서를 바꿔 원하는 글자를 쓰고 계셨다면 업데이트 뒤에도 같은 글자가 들어가도록 한 번 옮겨 두었습니다."
            ),
            Feature(
                icon: "hand.point.up.left.fill",
                tint: .pink,
                title: "롱키를 누른 채 다른 키를 눌러도",
                detail: "롱키를 누르고 있는 동안 다른 키나 한/영 · 123 키를 누르면 엉뚱한 글자(ㅈ9, $ 등)가 들어가던 문제를 고쳤습니다."
            ),
        ]),
        FeatureGroup(title: "진동 설정이 제대로 동작해요", features: [
            Feature(
                icon: "iphone.radiowaves.left.and.right",
                tint: .orange,
                title: "롱프레스 팝업 · 레이어 전환 진동",
                detail: "설정 › 소리 · 진동 › 이벤트별 햅틱의 '롱프레스 팝업'과 '레이어 전환'이 이제 실제로 동작합니다. 이전에는 켜고 꺼도 아무 변화가 없었습니다.\n\n그래서 업데이트 뒤에는 롱키 팝업이 뜰 때 짧은 진동이 울리고, 한/영 · 123 · #+= 키는 탭 진동 대신 조금 더 가벼운 레이어 전환 진동이 울립니다(진동 세기 설정과 상관없이 같은 세기). 원하지 않으면 같은 화면에서 각각 끄세요."
            ),
        ]),
        FeatureGroup(title: "배경 사진 크기를 조절할 수 있어요", features: [
            Feature(
                icon: "photo",
                tint: .teal,
                title: "사진 맞춤 · 사진 크기",
                detail: "설정 › 외형에서 배경 사진을 고르면 '사진 맞춤'(꽉 채우기 / 전체 보이기)과 '사진 크기'(50~100%)를 조절할 수 있습니다. 사진이 덮지 않는 곳은 기본 배경색으로 보입니다.\n\n사진을 고를 때 잘라 낸 부분은 다시 골라야 보입니다. 기본은 지금까지와 같은 꽉 채우기 100%입니다."
            ),
        ]),
        FeatureGroup(title: "키보드를 내릴 수 있어요", features: [
            Feature(
                icon: "keyboard.chevron.compact.down",
                tint: .indigo,
                title: "키보드 내림 키",
                detail: "설정 › 키보드 › 크기 · 전환 키에서 '키보드 내림 키'를 켜면 기능 행 맨 오른쪽(⏎ 옆)에 키보드를 내리는 키가 생깁니다. 한손 모드에서는 키보드 빈쪽의 버튼 아래에 나타납니다.\n\n아이패드는 처음부터 켜져 있어 스페이스바가 조금 좁아집니다. 원하지 않으면 같은 화면에서 끄세요."
            ),
        ]),
        FeatureGroup(title: "긋기 오타를 더 줄였어요", features: [
            Feature(
                icon: "scribble.variable",
                tint: .purple,
                title: "'네요'가 '느요'로 찍히던 문제",
                detail: "한 번에 휘어 그은 긋기의 끝부분이 짧으면 처음 조각의 대각선(ㅡ · ㅣ)으로 찍히던 오타를 고쳤습니다. '네요'가 '느요', '머'가 '므'로 찍히던 경우입니다."
            ),
            Feature(
                icon: "arrow.up.arrow.down",
                tint: .blue,
                title: "위아래를 여러 번 왕복해도 '요'",
                detail: "위 → 아래 → 위로 '요'를 넣은 뒤 위아래를 더 왕복하면 '유'로 바뀌던 동작을 고쳤습니다. 이제 왕복을 몇 번 이어도 '요'가 유지됩니다('유'도 마찬가지).\n\n'유'는 아래 → 위 → 아래로 그으세요."
            ),
            Feature(
                icon: "slash.circle",
                tint: .gray,
                title: "끈 대각선은 정말 꺼져요",
                detail: "설정 › 키보드 › 제스처 (긋기) › 방향별 모음 매핑에서 대각선을 '비활성'으로 꺼도 ㅣ · ㅡ 가 들어가던 문제를 고쳤습니다. 끈 대각선을 한 번만 그으면 아무것도 들어가지 않고, 그 대각선으로 시작하는 ㅢ 같은 조합은 그대로 쓸 수 있습니다.\n\n4방향 전용 모드에서 저장된 회전 각도가 계속 적용되던 문제도 고쳤습니다."
            ),
        ]),
        FeatureGroup(title: "단축어를 고치면 바로 반영돼요", features: [
            Feature(
                icon: "text.badge.checkmark",
                tint: .green,
                title: "단축어 수정 즉시 반영",
                detail: "앱에서 단축어의 트리거나 치환 문구를 고치거나 켜고 끈 것이, 이미 떠 있는 키보드에는 다시 띄울 때까지 반영되지 않던 문제를 고쳤습니다."
            ),
        ]),
        FeatureGroup(title: "두 엄지로 빠르게 쳐도 정확하게", features: [
            Feature(
                icon: "hands.and.sparkles.fill",
                tint: .pink,
                title: "'는'이 '너ㅡㄴ'으로 찍히던 오타",
                detail: "두 엄지로 빠르게 칠 때 앞 키를 떼기 전에 다음 키를 누르면, 앞 키가 긴 긋기로 잘못 읽혀 '는'이 '너ㅡㄴ', '니'가 '네'로 찍히던 문제를 고쳤습니다."
            ),
        ]),
        FeatureGroup(title: "한 손으로도 편하게", features: [
            Feature(
                icon: "keyboard.onehanded.right",
                tint: .blue,
                title: "한손 모드",
                detail: "설정 › 키보드 › 크기 · 전환 키 › 한손 모드에서 키보드를 왼쪽이나 오른쪽에 좁게 붙일 수 있습니다. 폭도 조절할 수 있습니다.\n\n키보드 빈쪽의 화살표로 반대쪽으로 옮기고, 네모 화살표로 전체 폭으로 돌아갑니다. 아이폰 세로 화면에서만 적용됩니다."
            ),
            Feature(
                icon: "dial.low",
                tint: .orange,
                title: "세로 라인별 보정 끄기",
                detail: "양끝 열의 긋기 각도 보정을 끌 수 있습니다. 설정 › 키보드 › 제스처 (긋기) › 세로 라인별 제스처 보정에서 끄면 모든 열을 똑같이 판정합니다. 기본은 지금처럼 켜져 있습니다."
            ),
            Feature(
                icon: "hand.tap.fill",
                tint: .green,
                title: "눌림 표시가 잘 보여요",
                detail: "자음을 짧게 탭해도 키를 누른 표시가 분명하게 보입니다."
            ),
        ]),
        FeatureGroup(title: "iOS 18 지원", features: [
            Feature(
                icon: "globe",
                tint: .teal,
                title: "iOS 18 · iPadOS 18",
                detail: "iOS 18 과 iPadOS 18 에서도 쓸 수 있습니다. 아이패드와 홈 버튼이 있는 아이폰, iOS 18 아이폰에서는 기능 행 왼쪽에 지구본 키가 자동으로 나타나 다른 키보드로 전환할 수 있습니다."
            ),
        ]),
        FeatureGroup(title: "다크 모드에서 키도 어두워져요", features: [
            Feature(
                icon: "moon.fill",
                tint: .indigo,
                title: "다크 모드 버튼 색",
                detail: "기본 그레이, 블루 포인트, 베이지 버튼은 다크 모드에서 키와 기능키가 자동으로 어두워집니다. 이전에는 배경만 어두워지고 키는 밝은 색 그대로였습니다. 다크 차콜, 네이비, 커스텀 색상은 그대로입니다.\n\n다크 모드에서도 밝은 키를 쓰고 싶다면 설정 › 외형 › 테마 모드를 '라이트'로 바꿔 보세요."
            ),
            Feature(
                icon: "circle.lefthalf.filled",
                tint: .gray,
                title: "테마 모드 설정이 적용돼요",
                detail: "설정 › 외형 › 테마 모드에서 '라이트'나 '다크'를 고르면 아이폰 화면 모드와 상관없이 키보드가 그 모드로 고정됩니다. 이전에는 이 설정이 키보드에 반영되지 않았습니다. 기본값 '시스템'은 지금처럼 화면 모드를 따릅니다."
            ),
        ]),
        FeatureGroup(title: "휘어 그은 긋기도 제대로 읽어요", features: [
            Feature(
                icon: "scribble.variable",
                tint: .pink,
                title: "'오타'가 '오티'로 찍히던 문제",
                detail: "오른쪽(ㅏ)으로 그을 때 시작이 살짝 위로 뜨면 ㅣ 로 찍히던 오타를 고쳤습니다. 왼쪽(ㅓ)으로 그을 때도 같습니다.\n\n위로 그은 끝이 오른쪽으로 흘러 '모'가 '뫄'로 찍힌다면 설정 › 키보드 › 긋기 › 복합모음 경로를 '세로 왕복만'으로 바꿔 보세요."
            ),
            Feature(
                icon: "text.badge.xmark",
                tint: .gray,
                title: "오타 후보 자동 표시",
                detail: "긋기로 입력한 직후 백스페이스로 지우면 개발자 리포트의 그 줄에 '✗지움'이 붙습니다. 오타가 잦을 때 리포트를 보내주시면 어떤 긋기가 오타였는지 바로 대조할 수 있습니다. 기록은 기기 안에만 남습니다."
            ),
        ]),
        FeatureGroup(title: "아래쪽 키가 바로 반응해요", features: [
            Feature(
                icon: "bolt.fill",
                tint: .green,
                title: "롱프레스 · 백스페이스 지연 수정",
                detail: "iOS 27 에서 키보드 아래쪽 키를 길게 누르거나 백스페이스를 꾹 누를 때, 누르는 순간의 진동까지 0.75초가량 늦던 문제를 고쳤습니다. 이제 위쪽 키와 똑같이 바로 반응합니다."
            ),
        ]),
        FeatureGroup(title: "6방향 긋기를 고를 수 있어요", features: [
            Feature(
                icon: "hexagon",
                tint: .indigo,
                title: "긋기 각도 — 6방향",
                detail: "대각선이 네 개라 방향 사이가 좁게 느껴졌다면, 설정 › 키보드 › 긋기 › 긋기 각도에서 '6방향 (↗ㅣ ↙ㅡ)' 또는 '6방향 (↖ㅣ ↘ㅡ)'을 골라 보세요. 상하좌우와 대각선 한 쌍만 남겨 방향마다 60° 씩 넓게 인식합니다. ㅘ ㅝ ㅐ ㅔ ㅢ 같은 복합모음 조합은 그대로입니다.\n\n오른손용 · 왼손용 프리셋도 이제 고르면 각도가 실제로 바뀝니다. 기본은 지금까지와 같은 8방향이라 바꾸지 않으면 달라지는 것이 없습니다."
            ),
        ]),
        FeatureGroup(title: "백스페이스가 글자째 지우게 할 수 있어요", features: [
            Feature(
                icon: "delete.left",
                tint: .teal,
                title: "삭제 단위 — 글자 단위",
                detail: "글자를 지울 때 모음만 지워지고 자음이 남는 게 불편하다면, 설정 › 키보드 › 백스페이스 › 삭제 단위를 '글자 단위'로 바꿔 보세요. 받침 없는 글자는 한 번에 지워지고(가 → 빈칸), 받침은 먼저 떨어집니다(한 → 하 → 빈칸). 2.0 이전 모아+ 의 동작입니다.\n\n기본은 지금까지와 같은 '자소 단위'(순정 모아키 동작)라 바꾸지 않으면 달라지는 것이 없습니다."
            ),
        ]),
        FeatureGroup(title: "진동이 안 되거나 설정이 반영되지 않을 때", features: [
            Feature(
                icon: "iphone.radiowaves.left.and.right",
                tint: .orange,
                title: "'전체 접근 허용'을 확인해 주세요",
                detail: "iOS 는 '전체 접근 허용'이 꺼진 키보드의 진동을 막고, 이 앱에서 바꾼 설정도 키보드에 전달하지 않습니다. 설정 → 일반 → 키보드 → 키보드 → 모아+ 에서 켜 주세요. 홈 화면 활성화 카드에도 이 단계를 적어 두었습니다. 키 입력은 외부로 전송되지 않습니다."
            ),
        ]),
        FeatureGroup(title: "ㅘ·ㅝ 긋기 경로를 고를 수 있어요", features: [
            Feature(
                icon: "arrow.turn.right.up",
                tint: .blue,
                title: "복합모음 경로 — 세로 왕복만",
                detail: "위로 긋는 끝이 오른쪽 위로 흘러 '모'가 '뫄'로 찍힌다면, 설정 › 키보드 › 긋기 › 복합모음 경로를 '세로 왕복만'으로 바꿔 보세요. 위 → 오른쪽 직각 경로는 ㅗ 로 남고, 위 → 아래 → 오른쪽 세로 왕복만 ㅘ 가 됩니다. 자음 키, 모음 키, ㅡ 키에 모두 적용됩니다.\n\n기본은 지금까지와 같은 '직각 꺾기 + 세로 왕복'이라 바꾸지 않으면 달라지는 것이 없습니다."
            ),
        ]),
        FeatureGroup(title: "영문 대문자가 편해졌어요", features: [
            Feature(
                icon: "hand.tap.fill",
                tint: .purple,
                title: "길게 눌러 대문자",
                detail: "영문 자판에서 글자 키를 꾹 누르면 대문자가 입력됩니다. 시프트를 따로 누르지 않아도 됩니다.\n\n원하지 않으시면 설정 › 키보드 › 입력 동작 › 영문에서 끌 수 있습니다."
            ),
            Feature(
                icon: "textformat",
                tint: .pink,
                title: "문장 첫 글자 자동 대문자",
                detail: "문장이 시작될 때 시프트가 자동으로 켜집니다. 아이폰 자체 설정은 서드파티 키보드로 전달되지 않아 직접 만들었습니다.\n\n기본은 꺼짐입니다. 설정 › 키보드 › 입력 동작 › 영문에서 켜세요. 이메일 주소나 검색창처럼 대문자가 어색한 입력란에서는 켜도 동작하지 않습니다."
            ),
            Feature(
                icon: "textformat.abc",
                tint: .blue,
                title: "영문 단축어가 대소문자를 가리지 않습니다",
                detail: "hi 로 등록한 단축어가 Hi 로 쳐도 변환됩니다. 자동 대문자를 켜면 문장 첫 글자가 대문자가 되는데, 영문 단축어는 대부분 문장 첫 단어라 그대로 두면 쓸 수 없었습니다. 한글 단축어는 달라지지 않습니다."
            ),
        ]),
        FeatureGroup(title: "키보드가 홈 제스처 구역을 피합니다", features: [
            Feature(
                icon: "iphone.gen3",
                tint: .pink,
                title: "하단 여백 자동 확보",
                detail: "홈 버튼이 없는 아이폰에서 스페이스바를 누르다 홈 화면으로 빠져나가는 일을 막기 위해, 화면 맨 아래 홈 제스처 구역을 비우고 키보드를 그만큼 올렸습니다. 키 크기는 그대로이고 키보드 전체 높이가 늘어납니다.\n\n예전 배치가 익숙하시면 설정 › 키보드 › 크기 · 전환 키 › 하단 여백에서 끌 수 있고, 더 올리고 싶으면 추가 여백으로 조절할 수 있습니다."
            ),
        ]),
        FeatureGroup(title: "진동 반응이 빨라졌어요", features: [
            Feature(
                icon: "hand.tap",
                tint: .orange,
                title: "누르는 순간 진동",
                detail: "키를 뗄 때가 아니라 누르는 순간 진동이 옵니다. 긋기 입력은 손가락이 붙어 있는 시간이 길어서, 획을 다 긋고 뗄 때 울리면 반응이 늦게 느껴졌습니다."
            ),
        ]),
        FeatureGroup(title: "단축어가 훨씬 자유로워졌어요", features: [
            Feature(
                icon: "text.badge.plus",
                tint: .blue,
                title: "기호가 들어간 단축어",
                detail: "마침표나 물음표를 넣은 단축어를 쓸 수 있습니다. 앞에 붙여도(.ㄱㅅ) 뒤에 붙여도(ㅏ..) 동작하고, 문장 뒤에 바로 이어 써도 변환됩니다."
            ),
            Feature(
                icon: "space",
                tint: .indigo,
                title: "변환 후 띄어쓰기 끄기",
                detail: "단축어를 확정한 스페이스를 결과 뒤에 남기지 않도록 설정할 수 있습니다. 마침표 같은 기호는 문장에 필요한 입력이라 그대로 유지됩니다."
            ),
            Feature(
                icon: "arrow.uturn.backward",
                tint: .teal,
                title: "되돌리기 켜고 끄기",
                detail: "변환 직후 백스페이스를 누르면 원래 글자로 되돌아가는 동작을 설정에서 끌 수 있습니다."
            ),
            Feature(
                icon: "shield.lefthalf.filled",
                tint: .green,
                title: "오변환 방지 · 트리거 제한",
                detail: "너무 짧은 단축어는 의도치 않게 변환되기 쉬워 기본적으로 막아 둡니다. 원하시면 설정에서 제한을 풀 수 있고, 이미 등록해 둔 단축어는 그대로 동작합니다."
            ),
        ]),
        FeatureGroup(title: "입력 방식 — 갤럭시 모아키 손버릇 그대로", features: [
            Feature(
                icon: "arrow.uturn.down",
                tint: .blue,
                title: "대각선 왕복으로 ㅐ·ㅔ·ㅢ",
                detail: "↗로 나갔다 ↙로 되돌아오면 ㅐ, ↖↘는 ㅔ, ↙↗는 ㅢ. 갤럭시에서 쓰던 왕복 손버릇이 그대로 통합니다."
            ),
            Feature(
                icon: "arrow.up.arrow.down",
                tint: .indigo,
                title: "ㅚ에서 이어 긋는 세로 체인",
                detail: "위·아래(ㅚ)로 긋고 →면 ㅘ, →←면 ㅙ, ←면 ㅕ. 고→괴→과→괘처럼 떼지 않고 이어집니다."
            ),
            Feature(
                icon: "circle.grid.cross",
                tint: .purple,
                title: "ㆍ 조합 확장",
                detail: "외+ㆍ=와, 위+ㆍ=워, 애+ㆍ=얘, 오+ㆍ=요↔오 토글까지 — 천지인 ㆍ 조합이 순정처럼 이어집니다."
            ),
            Feature(
                icon: "delete.left",
                tint: .teal,
                title: "한 자소씩 지우기",
                detail: "백스페이스가 받침 → 모음 → 자음 순서로 지웁니다. '한'에서 한 번 지우면 '하', '가'에서 지우면 'ㄱ'이 남습니다."
            ),
            Feature(
                icon: "checkmark.shield",
                tint: .green,
                title: "오타 완화",
                detail: "순정 모아키를 실측해 인식 기준을 맞췄습니다. 손을 뗄 때 튕기는 꼬리, 방향을 꺾는 모서리의 흔들림이 엉뚱한 모음으로 바뀌는 오타가 줄었습니다."
            ),
        ]),
        FeatureGroup(title: "새 도구", features: [
            Feature(
                icon: "graduationcap",
                tint: .orange,
                title: "튜토리얼 · 연습 새 단장",
                detail: "새 입력 경로에 맞춰 튜토리얼과 타이핑 연습을 다시 짰습니다. 왕복 ㅐ·ㅔ·ㅢ와 세로 체인을 여기서 익혀보세요."
            ),
            Feature(
                icon: "scope",
                tint: .pink,
                title: "긋기 테스트 — 획별 수치",
                detail: "설정 → 키보드 → 긋기 → 실시간 테스트에서 획마다 방향·각도·길이가 숫자로 보입니다. 어디서 오타가 나는지 직접 확인할 수 있습니다."
            ),
            Feature(
                icon: "note.text",
                tint: .brown,
                title: "입력 기록 보드",
                detail: "설정 하단의 보드에서 자유롭게 입력해 보고, 오타 사례를 저장해 개발자에게 메일로 바로 보낼 수 있습니다. 획별 계측이 함께 담겨 오타 분석이 빨라집니다."
            ),
        ]),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(groups) { group in
                        Text(group.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.top, 6)
                        ForEach(group.features) { featureRow($0) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            footer
        }
        .onDisappear { markSeen() }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 44))
                .foregroundColor(.accentColor)
            Text("이번 업데이트")
                .font(.title2.bold())
            Text("모아+ v\(Self.appVersion) 새로운 기능")
                .font(.callout)
                .foregroundColor(.secondary)
        }
        .padding(.top, 24)
        .padding(.bottom, 16)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                markSeen()
                dismiss()
            } label: {
                Text("시작하기")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.accentColor))
            }
            Text("홈의 ‘제스처 연습하기’와 ‘자판 연습’에서 새 입력법을 익혀보세요.")
                .font(.caption2)
                .foregroundColor(Color(.tertiaryLabel))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private func featureRow(_ f: Feature) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: f.icon)
                .font(.system(size: 22))
                .foregroundColor(f.tint)
                .frame(width: 38, height: 38)
                .background(Circle().fill(f.tint.opacity(0.15)))
            VStack(alignment: .leading, spacing: 4) {
                Text(f.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(f.detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
    }

    /// 현재 앱 버전(CFBundleShortVersionString). 트리거 비교와 동일한 값을 써야
    /// 모달이 닫힌 뒤 재표시되지 않는다.
    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.7.2"
    }

    private func markSeen() {
        if settings.lastSeenWhatsNewVersion != Self.appVersion {
            settings.lastSeenWhatsNewVersion = Self.appVersion
        }
    }
}

#Preview {
    NewFeaturesModalView()
}
