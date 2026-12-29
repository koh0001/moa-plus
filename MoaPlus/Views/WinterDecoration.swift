import SwiftUI

/// 홈 화면 겨울 장식을 켤지 정하는 날짜 판정. 12·1·2월에만 켜지고 3월 1일에 저절로 꺼진다.
enum WinterSeason {
    /// 기기 달력이 불기·일본력이어도 월은 양력으로 본다.
    static func isActive(on date: Date, timeZone: TimeZone = .current) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return [12, 1, 2].contains(calendar.component(.month, from: date))
    }
}

/// 내리는 눈. 글자를 가리지 않게 배경과 내용 **사이**에 깐다.
///
/// 눈송이 위치는 시각만의 함수라 상태가 없다 — 멈추면(`isPaused`) 그 자리에 그대로 떠 있다.
struct SnowfallView: View {
    var isPaused: Bool

    private static let flakeCount = 70

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isPaused)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for index in 0..<Self.flakeCount {
                    let flake = Self.flake(index, at: time, in: size)
                    context.fill(Path(ellipseIn: flake.rect), with: .color(.white.opacity(flake.opacity)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func flake(_ index: Int, at time: TimeInterval, in size: CGSize) -> (rect: CGRect, opacity: Double) {
        let depth = noise(index, 1)                       // 0 = 멀리(작고 느림), 1 = 가까이
        let diameter = 2 + depth * 4
        let travel = Double(size.height) + diameter * 2   // 화면 위에서 들어와 아래로 완전히 나갈 때까지
        let fallen = (noise(index, 2) * travel + time * (18 + depth * 34)).truncatingRemainder(dividingBy: travel)
        let sway = sin(time * (0.4 + noise(index, 3) * 0.5) + noise(index, 4) * 2 * .pi) * (6 + depth * 10)
        let x = noise(index, 5) * Double(size.width) + sway
        return (CGRect(x: x, y: fallen - diameter, width: diameter, height: diameter), 0.3 + depth * 0.5)
    }

    /// 0..<1 의 고정 난수. 매 프레임 같은 눈송이가 같은 값을 받아야 해서 `Double.random` 을 쓰지 않는다.
    static func noise(_ index: Int, _ salt: Int) -> Double {
        let value = sin(Double(index) * 12.9898 + Double(salt) * 78.233) * 43758.5453
        return value - value.rounded(.down)
    }
}

/// 네모난 것(아이콘·카드·버튼) 위에 쌓인 눈. 윗면은 둥근 둔덕, 아랫면은 흘러내린 물결.
struct SnowCapShape: Shape {
    let seed: Int
    /// 얹히는 상자의 모서리 반지름 — 눈의 양 끝이 둥근 모서리를 따라 내려앉는다.
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let inset = cornerRadius * 0.35
        let left = rect.minX + inset, right = rect.maxX - inset
        let count = max(3, Int((right - left) / 26))
        let step = (right - left) / CGFloat(count)
        let edgeY = rect.minY + rect.height * 0.62
        func random(_ i: Int, _ salt: Int) -> CGFloat { CGFloat(SnowfallView.noise(seed * 97 + i, salt)) }

        // 윗면: 왼쪽 → 오른쪽. 양 끝은 낮고 가운데로 갈수록 두껍다.
        let top = (0...count).map { i -> CGPoint in
            let edge = i == 0 || i == count
            let y = edge ? edgeY - rect.height * 0.12 : rect.minY + rect.height * 0.28 * random(i, 1)
            return CGPoint(x: left + CGFloat(i) * step, y: y)
        }
        // 아랫면: 오른쪽 → 왼쪽. 번갈아 흘러내려 물결이 된다.
        let bottom = (0...count).reversed().map { i -> CGPoint in
            let edge = i == 0 || i == count
            let drip = edge ? 0.12 : (i.isMultiple(of: 2) ? 0.22 + 0.16 * random(i, 2) : 0.02)
            return CGPoint(x: left + CGFloat(i) * step, y: edgeY + rect.height * drip)
        }

        var path = Path()
        path.move(to: top[0])
        Self.addSmoothLine(through: top, to: &path)
        path.addQuadCurve(to: bottom[0], control: CGPoint(x: right + inset * 0.6, y: edgeY))
        Self.addSmoothLine(through: bottom, to: &path)
        path.addQuadCurve(to: top[0], control: CGPoint(x: left - inset * 0.6, y: edgeY))
        path.closeSubpath()
        return path
    }

    /// 이웃한 두 점 사이를 수평 접선의 S 곡선으로 잇는다.
    private static func addSmoothLine(through points: [CGPoint], to path: inout Path) {
        for (from, to) in zip(points, points.dropFirst()) {
            let middle = (from.x + to.x) / 2
            path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
        }
    }
}

extension View {
    /// 윗변에 눈을 얹는다. 겹쳐 그리기만 하므로 배치·터치·VoiceOver 는 그대로다.
    @ViewBuilder
    func snowCapped(_ isSnowy: Bool, seed: Int, cornerRadius: CGFloat) -> some View {
        if isSnowy {
            overlay(alignment: .top) {
                SnowCapShape(seed: seed, cornerRadius: cornerRadius)
                    .fill(LinearGradient(colors: [.white, Color(red: 0.84, green: 0.90, blue: 1.0)],
                                         startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
                    .frame(height: 18)
                    .offset(y: -8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        } else {
            self
        }
    }
}
