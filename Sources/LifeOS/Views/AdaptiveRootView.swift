import SwiftUI

/// iPad-оптимизация (ТЗ §8 Phase 3): on a regular-width size class (iPad,
/// and an iPhone in some split-screen/Max configurations) the app shows a
/// two-column `NavigationSplitView` sidebar instead of the iPhone tab bar,
/// since a 5-tab bar wastes the extra width and hides the Phase 2/3 modules
/// behind "Ещё". Compact width (iPhone) keeps the familiar tab bar.
struct AdaptiveRootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("crmEnabled") private var crmEnabled = false

    @State private var selection: SidebarSection? = .today

    private enum SidebarSection: String, Hashable, CaseIterable, Identifiable {
        case today, tasks, goals, ideas, habits, library, lifeAreas, files, trips, crm, settings
        var id: String { rawValue }

        var title: String {
            switch self {
            case .today: return "Сегодня"
            case .tasks: return "Задачи"
            case .goals: return "Цели"
            case .ideas: return "Идеи"
            case .habits: return "Привычки"
            case .library: return "Библиотека"
            case .lifeAreas: return "Сферы жизни"
            case .files: return "Файлы"
            case .trips: return "Путешествия"
            case .crm: return "CRM"
            case .settings: return "Настройки"
            }
        }

        var systemImage: String {
            switch self {
            case .today: return "sun.max"
            case .tasks: return "checklist"
            case .goals: return "target"
            case .ideas: return "lightbulb"
            case .habits: return "flame"
            case .library: return "books.vertical"
            case .lifeAreas: return "chart.pie"
            case .files: return "folder"
            case .trips: return "airplane"
            case .crm: return "person.2"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        if horizontalSizeClass == .regular {
            NavigationSplitView {
                List(visibleSections, selection: $selection) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .tag(section)
                }
                .navigationTitle("Life OS")
            } detail: {
                NavigationStack {
                    detailView(for: selection ?? .today)
                }
                .id(selection)
            }
        } else {
            RootTabView()
        }
    }

    private var visibleSections: [SidebarSection] {
        SidebarSection.allCases.filter { $0 != .crm || crmEnabled }
    }

    @ViewBuilder
    private func detailView(for section: SidebarSection) -> some View {
        switch section {
        case .today: DashboardView()
        case .tasks: TasksListView()
        case .goals: GoalsListView()
        case .ideas: IdeasBoardView()
        case .habits: HabitsTodayView()
        case .library: LibraryView()
        case .lifeAreas: LifeAreasListView()
        case .files: FilesView()
        case .trips: TripsView()
        case .crm: CRMView()
        case .settings: SettingsView()
        }
    }
}

#Preview {
    AdaptiveRootView()
        .modelContainer(PreviewData.container)
}
