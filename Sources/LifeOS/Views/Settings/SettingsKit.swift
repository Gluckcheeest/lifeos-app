import SwiftUI

/// Цветная плитка-иконка для строк настроек.
struct SetIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(
                LinearGradient(colors: [color.opacity(0.98), color.opacity(0.68)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
    }
}

/// Строка настроек: плитка, заголовок, пояснение и произвольный правый край.
struct SetRow<Trailing: View>: View {
    let icon: String
    let color: Color
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: DS.s12) {
            SetIcon(symbol: icon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink).lineLimit(2)
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(DS.inkSoft).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing().fixedSize()
        }
        .padding(.horizontal, DS.s16)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

/// Строка-переход на другой экран.
struct SetLink<Dest: View>: View {
    let icon: String
    let color: Color
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    @ViewBuilder var destination: () -> Dest

    var body: some View {
        NavigationLink {
            destination().warmScreen()
        } label: {
            SetRow(icon: icon, color: color, title: title, subtitle: subtitle) {
                HStack(spacing: 6) {
                    if let value { Text(value).font(.subheadline).foregroundStyle(DS.inkSoft).lineLimit(1) }
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(DS.inkSoft.opacity(0.7))
                }
            }
        }
        .buttonStyle(PressStyle())
    }
}

/// Строка с переключателем.
struct SetToggle: View {
    let icon: String
    let color: Color
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        SetRow(icon: icon, color: color, title: title, subtitle: subtitle) {
            Toggle("", isOn: $isOn).labelsHidden().tint(DS.accent)
        }
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

struct SetDivider: View {
    var body: some View {
        Divider().overlay(DS.line).padding(.leading, 58)
    }
}

/// Группа строк на стеклянной поверхности с подписью сверху и пояснением снизу.
struct SetGroup<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title.uppercased())
                    .font(.system(.caption, weight: .semibold)).tracking(0.8)
                    .foregroundStyle(DS.inkSoft)
                    .padding(.leading, 6)
            }
            VStack(spacing: 0) { content() }
                .frame(maxWidth: .infinity)
                .background(GlassSurface())
                .clipShape(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
            if let footer {
                Text(footer)
                    .font(.footnote).foregroundStyle(DS.inkSoft)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Прокручиваемый экран настроек с единым отступом.
struct SetScreen<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) { content() }
                .padding(.horizontal, DS.s16)
                .padding(.top, DS.s8)
                .padding(.bottom, 110)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
