import SwiftUI
import UIKit

/// Дизайн-система «Тёплый свет»: тёплая бумажная палитра, один акцент,
/// нейтральные кнопки, спокойное движение. Все экраны берут цвета,
/// отступы и анимации только отсюда.
enum DS {
    static let ru = Locale(identifier: "ru_RU")
    // MARK: Цвета

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }

    static let bg = dynamic(light: 0xF5EFE6, dark: 0x0C0A12)
    static let surface = dynamic(light: 0xFFFBF5, dark: 0x17142A)
    static let surfaceHigh = dynamic(light: 0xEFE7DA, dark: 0x252140)
    static let line = dynamic(light: 0xE4DACB, dark: 0x2B2744)
    static let ink = dynamic(light: 0x2B241E, dark: 0xF6F2FC)
    static let inkSoft = dynamic(light: 0x8C8073, dark: 0xA79FBA)
    static let accent = dynamic(light: 0xD2662C, dark: 0xFF8A40)
    /// Кислотно-лаймовый акцент: только для активного (фильтр, главная кнопка, статус «в работе»).
    static let lime = Color(red: 0.85, green: 0.95, blue: 0.29)
    /// Текст на лайме.
    static let onLime = Color(red: 0.09, green: 0.10, blue: 0.05)

    static let green = dynamic(light: 0x5E9A6B, dark: 0x79B787)
    static let blue = dynamic(light: 0x5A84B3, dark: 0x7FA6D2)
    static let yellow = dynamic(light: 0xCFA23A, dark: 0xE2BC5A)
    static let gray = dynamic(light: 0x8E8A85, dark: 0xA7A29B)
    static let red = dynamic(light: 0xC55A4D, dark: 0xE0786B)
    static let brown = dynamic(light: 0x9A7355, dark: 0xB89274)
    static let purple = dynamic(light: 0x8B6FB0, dark: 0xA88FCB)
    static let pink = dynamic(light: 0xC77A93, dark: 0xDE97AE)

    static let accentGradient = LinearGradient(
        colors: [Color(red: 1.0, green: 0.55, blue: 0.25), Color(red: 0.93, green: 0.30, blue: 0.40)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let coolGradient = LinearGradient(
        colors: [Color(red: 0.36, green: 0.55, blue: 1.0), Color(red: 0.62, green: 0.40, blue: 0.95)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let greenGradient = LinearGradient(
        colors: [Color(red: 0.30, green: 0.80, blue: 0.55), Color(red: 0.15, green: 0.62, blue: 0.70)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    // MARK: Сетка

    static let s4: CGFloat = 4
    static let s8: CGFloat = 8
    static let s12: CGFloat = 12
    static let s16: CGFloat = 16
    static let s24: CGFloat = 24
    static let s32: CGFloat = 32

    static let rS: CGFloat = 10
    static let rM: CGFloat = 16
    static let rL: CGFloat = 22

    // MARK: Движение

    enum Motion {
        static let move = Animation.spring(duration: 0.4, bounce: 0)
        static let sheet = Animation.spring(duration: 0.3, bounce: 0.2)
        static let tap = Animation.snappy(duration: 0.25)
    }

    // MARK: Шрифты

    static func title(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold, design: AppFont.current.design ?? .default) }
    static func display(_ size: CGFloat = 44) -> Font { .system(size: size, weight: .heavy, design: AppFont.current.design ?? .rounded) }
    static func number(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold, design: AppFont.current.design ?? .rounded).monospacedDigit() }
}

// MARK: - Фон

struct WarmBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var colors: [Color] {
        if scheme == .dark {
            return [
                Color(red: 0.05, green: 0.04, blue: 0.08), Color(red: 0.20, green: 0.08, blue: 0.14), Color(red: 0.07, green: 0.06, blue: 0.16),
                Color(red: 0.10, green: 0.05, blue: 0.12), Color(red: 0.05, green: 0.04, blue: 0.08), Color(red: 0.16, green: 0.07, blue: 0.20),
                Color(red: 0.05, green: 0.04, blue: 0.08), Color(red: 0.06, green: 0.10, blue: 0.20), Color(red: 0.12, green: 0.06, blue: 0.10)
            ]
        }
        return [
            Color(red: 1.00, green: 0.90, blue: 0.80), Color(red: 1.00, green: 0.82, blue: 0.74), Color(red: 0.90, green: 0.85, blue: 1.00),
            Color(red: 0.98, green: 0.93, blue: 0.86), Color(red: 0.99, green: 0.95, blue: 0.90), Color(red: 1.00, green: 0.86, blue: 0.88),
            Color(red: 0.96, green: 0.94, blue: 0.90), Color(red: 0.88, green: 0.92, blue: 1.00), Color(red: 0.99, green: 0.93, blue: 0.86)
        ]
    }

    var body: some View {
        ZStack {
            DS.bg
            if #available(iOS 18.0, *) {
                if reduceMotion {
                    mesh(t: 0)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 12)) { ctx in
                        mesh(t: ctx.date.timeIntervalSinceReferenceDate)
                    }
                }
            } else {
                LinearGradient(colors: [colors[0], colors[5], colors[7]], startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.8)
            }
        }
        .ignoresSafeArea()
    }

    @available(iOS 18.0, *)
    private func mesh(t: Double) -> some View {
        let w = 0.05
        func d(_ a: Double, _ ph: Double) -> Float { Float(sin(t * 0.18 + ph) * a) }
        return MeshGradient(
            width: 3, height: 3,
            points: [
                [0, 0], [0.5 + d(w, 0), 0], [1, 0],
                [0, 0.5 + d(w, 1.2)], [0.5 + d(w, 2), 0.5 + d(w, 3)], [1, 0.5 + d(w, 4)],
                [0, 1], [0.5 + d(w, 5), 1], [1, 1]
            ],
            colors: colors
        )
        .opacity(scheme == .dark ? 1 : 0.9)
    }
}

/// Стеклянная поверхность карточки: материал, градиентная кромка, мягкая тень.
struct GlassSurface: View {
    var radius: CGFloat = DS.rL
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(scheme == .dark ? Color.white.opacity(0.05) : Color.white.opacity(0.55))
            .background(.ultraThinMaterial, in: shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(scheme == .dark ? 0.26 : 0.95), .white.opacity(scheme == .dark ? 0.04 : 0.15)],
                        startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
            )
            .shadow(color: .black.opacity(scheme == .dark ? 0.35 : 0.07), radius: 16, y: 8)
    }
}

extension View {
    /// Стеклянная форма: тёплый фон + полупрозрачные строки.
    func glassForm() -> some View {
        self.scrollContentBackground(.hidden)
            .background(WarmBackground())
            .listRowBackground(Color.white.opacity(0.07))
            .toolbarBackground(.hidden, for: .navigationBar)
    }

    func warmScreen() -> some View {
        background(WarmBackground())
            .scrollContentBackground(.hidden)
            .toolbarBackground(.hidden, for: .navigationBar)
    }

    func card(padding: CGFloat = DS.s16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassSurface())
            .scrollTransition(.animated(DS.Motion.move).threshold(.visible(0.92))) { c, phase in
                c.opacity(phase.isIdentity ? 1 : 0.55)
                    .scaleEffect(phase.isIdentity ? 1 : 0.965)
                    .blur(radius: phase.isIdentity ? 0 : 1.5)
            }
    }
}

// MARK: - Кнопки (нейтральные, без цвета)

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(duration: 0.22, bounce: 0.35), value: configuration.isPressed)
    }
}

struct PillButton: View {
    let title: String
    var systemImage: String?
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.system(.subheadline, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .foregroundStyle(prominent ? DS.onLime : DS.ink)
            .background {
                if prominent { Capsule().fill(DS.lime).shadow(color: DS.lime.opacity(0.4), radius: 10, y: 4) }
                else { Capsule().fill(.ultraThinMaterial) }
            }
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Мелкие компоненты

struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var trailing: AnyView?

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = nil
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(DS.title(22))
                .foregroundStyle(DS.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(DS.inkSoft)
            }
            Spacer()
            trailing
        }
        .padding(.horizontal, 4)
    }
}

struct Chip: View {
    let text: String
    var color: Color = DS.inkSoft
    var filled = false
    var onGlow = false

    /// Статусы «в процессе / в работе» подсвечиваются лаймом.
    private var isLive: Bool { ["В процессе", "В работе", "В фокусе"].contains(text) }

    var body: some View {
        Text(text)
            .font(.system(.footnote, weight: .medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(isLive ? DS.onLime : (onGlow ? Color.white : (filled ? DS.bg : color)))
            .background(isLive ? DS.lime : (onGlow ? Color.white.opacity(0.22) : (filled ? color : color.opacity(0.16))), in: Capsule())
            .shadow(color: filled ? color.opacity(0.35) : .clear, radius: 6, y: 2)
    }
}

struct ProgressRing: View {
    let value: Double
    var lineWidth: CGFloat = 10
    var color: Color = DS.accent

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, value)))
                .stroke(
                    AngularGradient(colors: [color.opacity(0.55), color], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.05, min(1, value)))),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.45), radius: lineWidth * 0.6)
        }
        .animation(.spring(duration: 0.8, bounce: 0.15), value: value)
    }
}

struct EmptyHint: View {
    let systemImage: String
    let text: String

    var body: some View {
        VStack(spacing: DS.s8) {
            Image(systemName: systemImage)
                .font(.system(size: 28, weight: .light))
                .symbolEffect(.pulse, options: .nonRepeating)
            Text(text)
                .font(.subheadline)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(DS.inkSoft)
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s24)
    }
}

/// Заголовок экрана в собственном стиле вместо системного large title.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    /// Двухтональный заголовок: начало «тихим» серым, последнее слово тёмным (как в редакционной вёрстке).
    private var twoToneTitle: Text {
        let words = title.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard words.count > 1, let last = words.last else { return Text(title).foregroundStyle(DS.ink) }
        return twoTone(title)
    }

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle.uppercased())
                        .font(.system(.caption, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(DS.inkSoft)
                }
                twoToneTitle
                    .font(DS.title(34)).tracking(-0.8)
            }
            Spacer()
            trailing()
        }
        .padding(.top, DS.s8)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle, trailing: { EmptyView() })
    }
}

struct CircleIconButton: View {
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(DS.ink)
                .frame(width: 40, height: 40)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 0.8))
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: systemImage)
    }
}

// MARK: - Цвета статусов / настроений

extension StatusGroup {
    var tint: Color {
        switch self {
        case .notStarted: return DS.gray
        case .inProgress: return DS.yellow
        case .complete: return DS.green
        }
    }
}


// MARK: - Аврора: гаммы доменов и плитки со свечением

enum Gamma {
    static func forName(_ name: String) -> Gamma {
        let all: [Gamma] = [.habits, .tasks, .goals, .ideas, .energy, .money, .trips]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return all[sum % all.count]
    }

    case habits, tasks, goals, ideas, energy, money, trips, pets

    var colors: [Color] {
        switch self {
        case .habits: return [Color(red: 0.42, green: 0.35, blue: 0.62), Color(red: 0.88, green: 0.44, blue: 0.37)]
        case .tasks: return [Color(red: 0.62, green: 0.35, blue: 0.75), Color(red: 0.88, green: 0.42, blue: 0.62)]
        case .goals: return [Color(red: 0.22, green: 0.32, blue: 0.80), Color(red: 0.36, green: 0.55, blue: 0.95)]
        case .ideas: return [Color(red: 0.10, green: 0.55, blue: 0.55), Color(red: 0.40, green: 0.80, blue: 0.62)]
        case .energy: return [Color(red: 0.90, green: 0.45, blue: 0.20), Color(red: 0.95, green: 0.72, blue: 0.30)]
        case .money: return [Color(red: 0.10, green: 0.50, blue: 0.40), Color(red: 0.55, green: 0.80, blue: 0.40)]
        case .trips: return [Color(red: 0.45, green: 0.30, blue: 0.80), Color(red: 0.25, green: 0.70, blue: 0.85)]
        case .pets: return [Color(red: 0.85, green: 0.45, blue: 0.20), Color(red: 0.96, green: 0.70, blue: 0.35)]
        }
    }

    var glow: Color {
        switch self {
        case .habits: return Color(red: 0.10, green: 0.04, blue: 0.06)
        case .tasks: return Color(red: 0.16, green: 0.03, blue: 0.14)
        case .goals: return Color(red: 0.88, green: 0.42, blue: 0.24)
        case .ideas: return Color(red: 0.03, green: 0.14, blue: 0.14)
        case .energy: return Color(red: 0.30, green: 0.08, blue: 0.02)
        case .money: return Color(red: 0.02, green: 0.14, blue: 0.10)
        case .trips: return Color(red: 0.08, green: 0.05, blue: 0.20)
        case .pets: return Color(red: 0.28, green: 0.07, blue: 0.10)
        }
    }
}

struct GlowBackground: View {
    let gamma: Gamma
    let corners: RectangleCornerRadii

    var body: some View {
        let shape = UnevenRoundedRectangle(cornerRadii: corners, style: .continuous)
        shape
            .fill(LinearGradient(colors: gamma.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(
                RadialGradient(
                    colors: [gamma.glow.opacity(0.9), gamma.glow.opacity(0)],
                    center: UnitPoint(x: 0.78, y: 0.72), startRadius: 0, endRadius: 110
                )
                .clipShape(shape)
            )
            .overlay(shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            .shadow(color: gamma.colors[1].opacity(0.30), radius: 16, y: 8)
    }
}

extension View {
    func glowTile(_ gamma: Gamma, tl: CGFloat = 26, tr: CGFloat = 26, br: CGFloat = 26, bl: CGFloat = 26) -> some View {
        let corners = RectangleCornerRadii(topLeading: tl, bottomLeading: bl, bottomTrailing: br, topTrailing: tr)
        return background(GlowBackground(gamma: gamma, corners: corners))
    }
}

// MARK: - Точечные цифры

/// Цифры из точек (матричный шрифт 3×5), как в референсах.
struct DotNumber: View {
    let text: String
    var dot: CGFloat = 5
    var color: Color = .white

    private static let patterns: [String] = [
        "111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001",
        "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"
    ]

    private var step: CGFloat { dot * 1.55 }
    private var chars: [Character] { Array(text) }
    private var width: CGFloat { max(0, CGFloat(chars.count) * step * 4 - step * 2 + dot) }
    private var height: CGFloat { step * 4 + dot }

    var body: some View {
        Canvas { ctx, _ in
            for (ci, ch) in chars.enumerated() {
                guard let n = ch.wholeNumberValue, n >= 0, n < Self.patterns.count else { continue }
                let bits = Array(Self.patterns[n])
                for i in 0..<15 where bits[i] == "1" {
                    let x = CGFloat(ci) * step * 4 + CGFloat(i % 3) * step
                    let y = CGFloat(i / 3) * step
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: dot, height: dot)), with: .color(color))
                }
            }
        }
        .frame(width: width, height: height)
        .accessibilityLabel(text)
    }
}

/// Двухтональный текст: всё кроме последнего слова «тихим» цветом, последнее слово — основным.
func twoTone(_ title: String, soft: Color = DS.inkSoft, strong: Color = DS.ink) -> Text {
    let words = title.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
    guard words.count > 1, let last = words.last else { return Text(title).foregroundStyle(strong) }
    return Text(words.dropLast().joined(separator: " ") + " ").foregroundStyle(soft) + Text(last).foregroundStyle(strong)
}
