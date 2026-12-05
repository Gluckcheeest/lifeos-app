import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case today, tasks, goals, ideas, more
    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Сегодня"
        case .tasks: return "Задачи"
        case .goals: return "Цели"
        case .ideas: return "Идеи"
        case .more: return "Ещё"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sun.max"
        case .tasks: return "checklist"
        case .goals: return "target"
        case .ideas: return "lightbulb"
        case .more: return "square.grid.2x2"
        }
    }

    var filledIcon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .tasks: return "checklist"
        case .goals: return "target"
        case .ideas: return "lightbulb.fill"
        case .more: return "square.grid.2x2.fill"
        }
    }
}

/// Своя оболочка: у каждой вкладки собственный NavigationStack
/// (экраны внутри больше не создают вложенные стеки) и своя нижняя панель.
struct RootTabView: View {
    @State private var selection: AppTab = .today

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(AppTab.allCases) { tab in
                NavigationStack {
                    content(for: tab)
                }
                .opacity(selection == tab ? 1 : 0)
                .allowsHitTesting(selection == tab)
                .accessibilityHidden(selection != tab)
            }

            TabBar(selection: $selection)
        }
        .background(WarmBackground())
        .tint(DS.accent)
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .today: DashboardView()
        case .tasks: TasksListView()
        case .goals: GoalsListView()
        case .ideas: IdeasBoardView()
        case .more: MoreMenuView()
        }
    }
}

private struct TabBar: View {
    @Binding var selection: AppTab
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isOn = selection == tab
                Button {
                    withAnimation(DS.Motion.tap) { selection = tab }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: isOn ? tab.filledIcon : tab.icon)
                            .font(.system(size: 20, weight: .regular))
                            .symbolEffect(.bounce, value: isOn)
                        Text(tab.title)
                            .font(.system(size: 10, weight: isOn ? .semibold : .medium))
                    }
                    .foregroundStyle(isOn ? DS.ink : DS.inkSoft)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if isOn {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(DS.surfaceHigh)
                                .matchedGeometryEffect(id: "pill", in: ns)
                        }
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(tab.title)
            }
        }
        .padding(6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 6)
        .padding(.horizontal, DS.s16)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

#Preview {
    RootTabView()
        .modelContainer(PreviewData.container)
}
