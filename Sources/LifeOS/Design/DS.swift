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

    static let bg = dynamic(light: 0xF5EFE6, dark: 0x181411)
    static let surface = dynamic(light: 0xFFFBF5, dark: 0x241F1A)
    static let surfaceHigh = dynamic(light: 0xEFE7DA, dark: 0x2F2922)
    static let line = dynamic(light: 0xE4DACB, dark: 0x3A332B)
    static let ink = dynamic(light: 0x2B241E, dark: 0xF4EDE3)
    static let inkSoft = dynamic(light: 0x8C8073, dark: 0xA39786)
    static let accent = dynamic(light: 0xD2662C, dark: 0xE88A4F)

    static let green = dynamic(light: 0x5E9A6B, dark: 0x79B787)
    static let blue = dynamic(light: 0x5A84B3, dark: 0x7FA6D2)
    static let yellow = dynamic(light: 0xCFA23A, dark: 0xE2BC5A)
    static let gray = dynamic(light: 0x8E8A85, dark: 0xA7A29B)
    static let red = dynamic(light: 0xC55A4D, dark: 0xE0786B)
    static let brown = dynamic(light: 0x9A7355, dark: 0xB89274)
    static let purple = dynamic(light: 0x8B6FB0, dark: 0xA88FCB)
    static let pink = dynamic(light: 0xC77A93, dark: 0xDE97AE)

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

    static func title(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .semibold, design: .serif) }
    static func number(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
}

// MARK: - Фон

struct WarmBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            DS.bg
            // Один мягкий «источник света» сверху; статичный, не анимируется.
            RadialGradient(
                colors: [DS.accent.opacity(0.14), .clear],
                center: .init(x: 0.85, y: 0),
                startRadius: 0,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

extension View {
    func warmScreen() -> some View {
        background(WarmBackground())
            .scrollContentBackground(.hidden)
            .toolbarBackground(.hidden, for: .navigationBar)
    }

    func card(padding: CGFloat = DS.s16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                    .strokeBorder(DS.line, lineWidth: 0.5)
            )
    }
}

// MARK: - Кнопки (нейтральные, без цвета)

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(DS.Motion.tap, value: configuration.isPressed)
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
            .foregroundStyle(prominent ? DS.bg : DS.ink)
            .background(prominent ? DS.ink : DS.surfaceHigh, in: Capsule())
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

    var body: some View {
        Text(text)
            .font(.system(.footnote, weight: .medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(filled ? DS.bg : color)
            .background(filled ? color : color.opacity(0.14), in: Capsule())
    }
}

struct ProgressRing: View {
    let value: Double
    var lineWidth: CGFloat = 10
    var color: Color = DS.accent

    var body: some View {
        ZStack {
            Circle().stroke(DS.surfaceHigh, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, value)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(DS.Motion.move, value: value)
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

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle.uppercased())
                        .font(.system(.caption, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(DS.inkSoft)
                }
                Text(title)
                    .font(DS.title(36))
                    .foregroundStyle(DS.ink)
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
                .background(DS.surfaceHigh, in: Circle())
        }
        .buttonStyle(PressStyle())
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
