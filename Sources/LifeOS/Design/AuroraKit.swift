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
                DotNumber(text: value, dot: 5, color: .white)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(.white.opacity(0.85)).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if let progress {
                ZStack {
                    ProgressRing(value: progress, lineWidth: 8, color: .white)
                    Text("\(Int(progress * 100))%").font(DS.number(14)).foregroundStyle(.white)
                        .contentTransition(.numericText(value: progress))
                }
                .frame(width: 70, height: 70)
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
            .foregroundStyle(active ? .white : DS.ink)
            .background {
                if active { Capsule().fill(DS.accentGradient) } else { Capsule().fill(DS.surfaceHigh) }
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
                Text(title).font(.system(.title3, weight: .bold)).lineLimit(1)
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
