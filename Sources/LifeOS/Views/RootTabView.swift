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
    @State private var selection: AppTab = AppTab(rawValue: UserDefaults.standard.string(forKey: "shotApp") ?? "") ?? .today
    @State private var quickAdd: QuickAdd?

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

            quickAddButton
            TabBar(selection: $selection)
            FlightOverlay()
        }
        .sheet(item: $quickAdd) { kind in
            NavigationStack {
                switch kind {
                case .task: TaskEditView(task: nil)
                case .idea: IdeaEditView(idea: nil)
                case .achievement: AchievementEditView(item: nil)
                }
            }
        }
        .background(WarmBackground())
        .tint(DS.accent)
    }

    private var quickAddButton: some View {
        Menu {
            Button { quickAdd = .task } label: { Label("Задача", systemImage: "checkmark.circle") }
            Button { quickAdd = .idea } label: { Label("Идея", systemImage: "lightbulb") }
            Button { quickAdd = .achievement } label: { Label("Достижение", systemImage: "star") }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(DS.onLime)
                .frame(width: 56, height: 56)
                .background(DS.lime, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                .shadow(color: DS.lime.opacity(0.45), radius: 16, y: 6)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: quickAdd)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, DS.s16)
        .padding(.bottom, 92)
        .accessibilityLabel("Быстро добавить")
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

enum QuickAdd: String, Identifiable {
    case task, idea, achievement
    var id: String { rawValue }
}

private struct TabBar: View {
    @Binding var selection: AppTab
    @Namespace private var ns
    @Environment(\.colorScheme) private var scheme

    private var rimColors: [Color] {
        let top: Double = scheme == .dark ? 0.3 : 0.95
        return [Color.white.opacity(top), Color.white.opacity(0.05)]
    }
    private var tintFill: Color {
        scheme == .dark ? Color.black.opacity(0.35) : Color.white.opacity(0.5)
    }
    private var shadowColor: Color {
        Color.black.opacity(scheme == .dark ? 0.5 : 0.14)
    }

    var body: some View {
        let rim = LinearGradient(colors: rimColors, startPoint: .top, endPoint: .bottom)
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: Capsule())
        .background(tintFill, in: Capsule())
        .overlay(Capsule().strokeBorder(rim, lineWidth: 1))
        .shadow(color: shadowColor, radius: 22, y: 10)
        .padding(.horizontal, DS.s16)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isOn = selection == tab
        return Button {
            withAnimation(.spring(duration: 0.45, bounce: 0.28)) { selection = tab }
        } label: {
            tabLabel(tab, isOn: isOn)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(tab.title)
    }

    private func tabLabel(_ tab: AppTab, isOn: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: isOn ? tab.filledIcon : tab.icon)
                .font(.system(size: 18, weight: .semibold))
                .symbolEffect(.bounce, value: isOn)
            if isOn {
                Text(tab.title)
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
                    .transition(.blurReplace)
            }
        }
        .foregroundStyle(isOn ? Color.white : DS.inkSoft)
        .padding(.horizontal, isOn ? 16 : 12)
        .frame(height: 46)
        .frame(maxWidth: isOn ? nil : .infinity)
        .background {
            if isOn {
                Capsule().fill(DS.accentGradient)
                    .shadow(color: DS.accent.opacity(0.5), radius: 12, y: 4)
                    .matchedGeometryEffect(id: "pill", in: ns)
            }
        }
        .contentShape(Capsule())
    }
}

#Preview {
    RootTabView()
        .modelContainer(PreviewData.container)
}
