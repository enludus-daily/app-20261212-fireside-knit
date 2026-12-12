import SwiftUI

/// 冬の夜の暖炉の部屋。暗い暖色の地・火の橙・生成りの毛糸・ステッチの縁取り・丸い太字
enum Theme {
    // 部屋
    static let night = Color(hex: 0x170D14)
    static let room = Color(hex: 0x2B1611)
    static let roomWarm = Color(hex: 0x40201A)
    static let felt = Color(hex: 0x24130F)
    static let feltHigh = Color(hex: 0x33201A)
    static let windowNight = Color(hex: 0x1F2C4A)
    static let snow = Color(hex: 0xE9F1F7)
    // 火
    static let ember = Color(hex: 0xE8743B)
    static let emberDeep = Color(hex: 0xA8431F)
    static let flame = Color(hex: 0xFFC46B)
    static let glow = Color(hex: 0xFFE2A8)
    // 毛糸と木
    static let cream = Color(hex: 0xF4E7D0)
    static let creamSoft = Color(hex: 0xD8C3A2)
    static let wood = Color(hex: 0xA8743F)
    static let woodDark = Color(hex: 0x5E3B21)
    static let berry = Color(hex: 0xC8463A)
    static let pine = Color(hex: 0x5E9A6E)
    static let gold = Color(hex: 0xF2C14E)

    // 書体：見出しは丸く太い字、数字は等幅
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .black, design: .rounded) }
    static func heading(_ size: CGFloat = 19) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static let body = Font.system(size: 16, weight: .medium, design: .rounded)
    static let label = Font.system(size: 16, weight: .bold, design: .rounded)
    static let caption = Font.system(size: 13, weight: .semibold, design: .rounded)
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded).monospacedDigit() }

    // 角丸の段階
    static let radiusS: CGFloat = 10
    static let radiusM: CGFloat = 18
    static let radiusL: CGFloat = 26

    /// 部屋の地：上は夜、下は火のあたたかさ
    static func roomBackground() -> some View {
        ZStack {
            LinearGradient(colors: [night, room, roomWarm], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [ember.opacity(0.28), .clear], center: UnitPoint(x: 0.15, y: 1.0), startRadius: 10, endRadius: 520)
        }
        .allowsHitTesting(false)
    }
}

/// フェルトの板：ステッチの縁取り（点線）
struct FeltPlate: ViewModifier {
    var fill: Color = Theme.felt
    var radius: CGFloat = Theme.radiusM

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: radius - 5, style: .continuous)
                            .inset(by: 5)
                            .stroke(Theme.cream.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 5]))
                    )
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 6)
                    .allowsHitTesting(false)
            )
    }
}

extension View {
    func feltPlate(fill: Color = Theme.felt, radius: CGFloat = Theme.radiusM) -> some View {
        modifier(FeltPlate(fill: fill, radius: radius))
    }
}

/// 主なボタン：火の色の毛糸の札。押すと沈む
struct YarnButtonStyle: ButtonStyle {
    var prominent = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.heading(18))
            .foregroundStyle(prominent ? Theme.night : Theme.cream)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                Capsule(style: .continuous)
                    .fill(prominent ? AnyShapeStyle(LinearGradient(colors: [Theme.flame, Theme.ember], startPoint: .top, endPoint: .bottom))
                                    : AnyShapeStyle(Theme.feltHigh))
                    .overlay(
                        Capsule(style: .continuous)
                            .inset(by: 4)
                            .stroke((prominent ? Theme.night : Theme.cream).opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    )
                    .shadow(color: (prominent ? Theme.ember : .black).opacity(configuration.isPressed ? 0.1 : 0.4), radius: 8, y: configuration.isPressed ? 1 : 5)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// 毛糸玉（巻いた糸の筋）
struct YarnBall: View {
    var color: Color
    var filled = true

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let circle = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            if filled {
                ctx.fill(circle, with: .color(color))
                ctx.clip(to: circle)
                for i in 0..<5 {
                    var p = Path()
                    let off = CGFloat(i - 2) * r * 0.42
                    p.addArc(center: CGPoint(x: c.x + off - r, y: c.y - r * 0.2), radius: r * 1.3, startAngle: .degrees(-70), endAngle: .degrees(70), clockwise: false)
                    ctx.stroke(p, with: .color(.black.opacity(0.22)), lineWidth: max(1, r * 0.12))
                }
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.75, y: c.y - r * 0.9, width: r * 1.1, height: r * 1.8)),
                           with: .color(.white.opacity(0.18)), lineWidth: max(1, r * 0.1))
            } else {
                ctx.stroke(circle, with: .color(color.opacity(0.6)), style: StrokeStyle(lineWidth: max(1, r * 0.14), dash: [r * 0.3, r * 0.25]))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 星（仕上がりの評価）
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < stars ? Theme.gold : Theme.creamSoft.opacity(0.5))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("星 \(stars)"))
    }
}

/// 画面の文字を LocalizedStringKey のまま選ぶための印（strings.py が集める）
func L(_ key: LocalizedStringKey) -> LocalizedStringKey { key }
