import SwiftUI

// MARK: - Аврора: общие компоненты для новых экранов

/// Появление с лёгким подъёмом и задержкой по индексу (отключается при «уменьшить движение»).
struct AppearStagger: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 16)
            .scaleEffect(shown || reduceMotion ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true; return }
                withAnimation(.spring(duration: 0.5, bounce: 0.0).delay(Double(min(index, 10)) * 0.045)) { shown = true }
            }
    }
}

extension View {
    func appear(_ index: Int = 0) -> some View { modifier(AppearStagger(index: index)) }
}

/// Большая плитка-шапка экрана: подпись, крупное число, пояснение и необязательное кольцо.
struct AuroraHero: View {
    let gamma: Gamma
    let caption: String
    let value: String
    var subtitle: String = ""
    var progress: Double? = nil
    var icon: String = "sparkles"

    var body: some View {
        HStack(alignment: .center, spacing: DS.s16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                    Text(caption.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(0.8)
                }
                .foregroundStyle(.white.opacity(0.9))
                Text(value).font(DS.number(44)).foregroundStyle(.white).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(.white.opacity(0.85)).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if let progress {
                GlassOrb(value: progress)
                    .frame(width: 74, height: 74)
                .animation(DS.Motion.move, value: progress)
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(gamma, tl: 32, tr: 32, br: 32, bl: 14)
    }
}

/// Строка списка в стиле Авроры: градиентная плитка с белым текстом и чередующимися углами.
struct AuroraRow<Content: View>: View {
    let gamma: Gamma
    var index: Int = 0
    @ViewBuilder var content: () -> Content

    var body: some View {
        let even = index % 2 == 0
        content()
            .foregroundStyle(.white)
            .padding(DS.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glowTile(gamma, tl: even ? 26 : 14, tr: even ? 14 : 26, br: 26, bl: 26)
            .appear(index)
    }
}

/// Круглый градиентный бейдж с номером или иконкой.
struct AuroraBadge: View {
    let text: String
    var gamma: Gamma = .goals

    var body: some View {
        Text(text)
            .font(DS.number(15)).foregroundStyle(.white)
            .frame(width: 36, height: 36)
            .background(LinearGradient(colors: gamma.colors, startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.2), lineWidth: 1))
    }
}

/// Нажимаемый чип-фильтр с градиентом в активном состоянии.
struct AuroraChip: View {
    let text: String
    let active: Bool

    var body: some View {
        Text(text)
            .font(.system(.footnote, weight: .semibold))
            .padding(.horizontal, 14).padding(.vertical, 8)
            .foregroundStyle(active ? DS.onLime : DS.ink)
            .background {
                if active { Capsule().fill(DS.lime) } else { Capsule().fill(.ultraThinMaterial).overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8)) }
            }
            .animation(DS.Motion.tap, value: active)
    }
}

/// Компактный градиентный баннер для редакторов: иконка, подпись и крупный заголовок.
struct AuroraBanner: View {
    let gamma: Gamma
    let icon: String
    let caption: String
    let title: String

    var body: some View {
        HStack(spacing: DS.s12) {
            Image(systemName: icon).font(.system(size: 22, weight: .semibold))
                .frame(width: 48, height: 48)
                .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(caption.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                twoTone(title, soft: .white.opacity(0.65), strong: .white).font(.system(.title3, weight: .bold)).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(gamma, tl: 28, tr: 14, br: 28, bl: 28)
        .appear(0)
    }
}

extension View {
    /// Панель в стиле Авроры для блоков с полями ввода: градиентная плитка, внутри тёмная схема для читаемости.
    func auroraPanel(_ gamma: Gamma, index: Int = 0) -> some View {
        let even = index % 2 == 0
        return self
            .environment(\.colorScheme, .dark)
            .padding(DS.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glowTile(gamma, tl: even ? 26 : 14, tr: even ? 14 : 26, br: 26, bl: 26)
    }
}

/// Центр «полёта» записи: после сохранения плашка вылетает к кнопке «+».
@Observable
final class FlightCenter {
    static let shared = FlightCenter()
    var token = 0
    var title = ""
    var icon = "checkmark"

    func fire(_ title: String, icon: String = "checkmark") {
        self.title = title
        self.icon = icon
        token += 1
    }
}

struct FlightOverlay: View {
    private let center = FlightCenter.shared
    @State private var visible = false
    @State private var flying = false

    var body: some View {
        ZStack {
            if visible {
                HStack(spacing: 8) {
                    Image(systemName: center.icon).font(.system(size: 15, weight: .bold)).foregroundStyle(DS.lime)
                    Text(center.title).font(.system(.subheadline, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(DS.lime, lineWidth: 1.4))
                .shadow(color: DS.lime.opacity(0.35), radius: 18, y: 8)
                .scaleEffect(flying ? 0.18 : 1)
                .offset(x: flying ? 150 : 0, y: flying ? 290 : 0)
                .opacity(flying ? 0 : 1)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
        .onChange(of: center.token) { _, _ in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 400_000_000)
                flying = false
                withAnimation(.spring(duration: 0.35, bounce: 0.25)) { visible = true }
                try? await Task.sleep(nanoseconds: 650_000_000)
                withAnimation(.easeIn(duration: 0.55)) { flying = true }
                try? await Task.sleep(nanoseconds: 600_000_000)
                visible = false
            }
        }
    }
}

// MARK: - Стеклянные капсулы и шарик прогресса

/// Стеклянный сегментный переключатель: матовая капсула, активный сегмент лаймовый и «переезжает» между вариантами.
struct AuroraSegmented<T: Hashable>: View {
    @Binding var selection: T
    let items: [(T, String)]
    @Namespace private var thumb

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items.indices, id: \.self) { i in
                let item = items[i]
                let active = selection == item.0
                Button {
                    withAnimation(.spring(duration: 0.38, bounce: 0.18)) { selection = item.0 }
                } label: {
                    Text(item.1)
                        .font(.system(.footnote, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(active ? DS.onLime : DS.ink)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background {
                            if active { Capsule().fill(DS.lime).matchedGeometryEffect(id: "thumb", in: thumb) }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background {
            ZStack {
                LinearGradient(colors: [DS.lime.opacity(0.22), Color.pink.opacity(0.18), Color.orange.opacity(0.16)], startPoint: .leading, endPoint: .trailing)
                    .blur(radius: 14)
                Capsule().fill(.ultraThinMaterial)
            }
            .clipShape(Capsule())
        }
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Стеклянный шарик прогресса: матовая сфера, «жидкость» поднимается до нужного уровня, блик сверху.
struct GlassOrb: View {
    let value: Double
    private var level: Double { min(max(value, 0), 1) }

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(0.12))
            GeometryReader { g in
                ZStack(alignment: .bottom) {
                    Color.clear
                    Rectangle()
                        .fill(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.28)], startPoint: .top, endPoint: .bottom))
                        .frame(height: g.size.height * level)
                        .overlay(alignment: .top) { Rectangle().fill(DS.lime.opacity(level > 0 ? 0.95 : 0)).frame(height: 2) }
                        .animation(.spring(duration: 0.7, bounce: 0.2), value: level)
                }
            }
            .clipShape(Circle())
            Circle().fill(RadialGradient(colors: [.white.opacity(0.55), .clear], center: UnitPoint(x: 0.28, y: 0.22), startRadius: 1, endRadius: 30))
            Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.2)
            Text("\(Int((level * 100).rounded()))%")
                .font(DS.number(14)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                .contentTransition(.numericText(value: level))
        }
    }
}
