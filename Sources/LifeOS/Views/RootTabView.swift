import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case today, tasks, calendar, habits, matrix, capture, goals, ideas, more
    var id: String { rawValue }

    static let storageKey = "barTabs"
    static let defaultRaw = "today,tasks,goals,ideas"
    /// Сколько вкладок можно держать в панели (кроме «Ещё»).
    static let maxBar = 4

    /// Вкладки панели из сохранённой строки; «Ещё» всегда последняя.
    static func parse(_ raw: String, includeMore: Bool = true) -> [AppTab] {
        var result: [AppTab] = []
        for part in raw.split(separator: ",") {
            if let t = AppTab(rawValue: String(part)), t != .more, !result.contains(t), result.count < maxBar {
                result.append(t)
            }
        }
        if result.isEmpty { result = [.today, .tasks, .goals, .ideas] }
        return includeMore ? result + [.more] : result
    }

    var title: String {
        switch self {
        case .today: return "Сегодня"
        case .tasks: return "Задачи"
        case .calendar: return "Календарь"
        case .habits: return "Привычки"
        case .matrix: return "Матрица"
        case .capture: return "Мысли"
        case .goals: return "Цели"
        case .ideas: return "Идеи"
        case .more: return "Ещё"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sun.max"
        case .tasks: return "checklist"
        case .calendar: return "calendar"
        case .habits: return "flame"
        case .matrix: return "square.grid.2x2"
        case .capture: return "sparkles"
        case .goals: return "target"
        case .ideas: return "lightbulb"
        case .more: return "ellipsis"
        }
    }

    var filledIcon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .tasks: return "checklist"
        case .calendar: return "calendar"
        case .habits: return "flame.fill"
        case .matrix: return "square.grid.2x2.fill"
        case .capture: return "sparkles"
        case .goals: return "target"
        case .ideas: return "lightbulb.fill"
        case .more: return "ellipsis"
        }
    }
}

/// Своя оболочка: у каждой вкладки собственный NavigationStack
/// (экраны внутри больше не создают вложенные стеки) и своя нижняя панель.
struct RootTabView: View {
    @State private var selection: AppTab = AppTab(rawValue: UserDefaults.standard.string(forKey: "shotApp") ?? "") ?? .today
    @State private var quickAdd: QuickAdd?
    /// Какие вкладки сейчас на корневом экране (на вложенных панель и «+» прячутся).
    @State private var atRoot: [AppTab: Bool] = [:]
    @AppStorage(AppTab.storageKey) private var barRaw = AppTab.defaultRaw

    private var tabs: [AppTab] { AppTab.parse(barRaw) }

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(tabs) { tab in
                NavigationStack {
                    content(for: tab)
                        .safeAreaPadding(.bottom, 96)
                        .background(NavRootProbe { atRoot[tab] = $0 })
                }
                .opacity(selection == tab ? 1 : 0)
                .allowsHitTesting(selection == tab)
                .accessibilityHidden(selection != tab)
            }

            let showChrome = atRoot[selection] ?? true
            LinearGradient(colors: [DS.bg.opacity(0), DS.bg.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                .frame(height: 130)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .opacity(showChrome ? 1 : 0)

            quickAddButton
                .opacity(showChrome ? 1 : 0)
                .scaleEffect(showChrome ? 1 : 0.8)
                .allowsHitTesting(showChrome)
            TabBar(selection: $selection, tabs: tabs)
                .offset(y: showChrome ? 0 : 120)
                .opacity(showChrome ? 1 : 0)
                .allowsHitTesting(showChrome)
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
        .animation(.spring(duration: 0.38, bounce: 0.05), value: atRoot[selection] ?? true)
        .tint(DS.accent)
        .onChange(of: barRaw) { _, _ in
            if !tabs.contains(selection) { selection = tabs.first ?? .today }
        }
    }

    private var quickAddButton: some View {
        Menu {
            Button { quickAdd = .task } label: { Label("Задача", systemImage: "checkmark.circle") }
            Button { quickAdd = .idea } label: { Label("Идея", systemImage: "lightbulb") }
            Button { quickAdd = .achievement } label: { Label("Достижение", systemImage: "star") }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(DS.ink)
                .frame(width: 58, height: 58)
                .contentShape(Circle())
        }
        .controlGlass(Circle())
        .sensoryFeedback(.impact(weight: .medium), trigger: quickAdd)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, DS.s16)
        .padding(.bottom, 94)
        .accessibilityLabel("Быстро добавить")
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .today: DashboardView()
        case .tasks: TasksListView()
        case .calendar: MonthCalendarView().warmScreen()
        case .habits: HabitsTodayView().warmScreen()
        case .matrix: EisenhowerView().warmScreen()
        case .capture: CaptureView().warmScreen()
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
    let tabs: [AppTab]
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs) { tab in
                tabButton(tab)
            }
        }
        .padding(5)
        .controlGlass(Capsule(), interactive: false)
        .padding(.horizontal, DS.s16)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isOn = selection == tab
        return Button {
            withAnimation(.spring(duration: 0.4, bounce: 0.12)) { selection = tab }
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
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .transition(.blurReplace)
            }
        }
        .foregroundStyle(isOn ? DS.bg : DS.inkSoft)
        .padding(.horizontal, isOn ? 14 : 8)
        .frame(height: 46)
        .frame(maxWidth: isOn ? nil : .infinity)
        .layoutPriority(isOn ? 1 : 0)
        .background {
            if isOn {
                Capsule().fill(DS.ink)
                    .matchedGeometryEffect(id: "pill", in: ns)
            }
        }
        .contentShape(Capsule())
    }
}

/// Узнаёт, стоит ли вкладка на корневом экране: при переходе вглубь корень пропадает из виду,
/// при возврате появляется. Так панель и «+» прячутся на вложенных экранах.
struct NavRootProbe: UIViewControllerRepresentable {
    let onChange: (Bool) -> Void

    func makeUIViewController(context: Context) -> Probe {
        let vc = Probe()
        vc.onChange = onChange
        return vc
    }

    func updateUIViewController(_ vc: Probe, context: Context) { vc.onChange = onChange }

    final class Probe: UIViewController {
        var onChange: ((Bool) -> Void)?

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            report()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            report()
        }

        private func report() {
            let depth = navigationController?.viewControllers.count ?? 1
            let notify = onChange
            DispatchQueue.main.async { notify?(depth <= 1) }
        }
    }
}

#Preview {
    RootTabView()
        .modelContainer(PreviewData.container)
}
