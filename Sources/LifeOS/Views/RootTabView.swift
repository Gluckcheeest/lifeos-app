import SwiftUI

/// Tab bar (ТЗ §6): Сегодня · Задачи · Цели · Идеи · Ещё (Привычки,
/// Библиотека, Сферы жизни, Настройки). CRM, Путешествия and Файлы are
/// Phase 3 and will join "Ещё" once they're built.
struct RootTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Сегодня", systemImage: "sun.max") }

            TasksListView()
                .tabItem { Label("Задачи", systemImage: "checklist") }

            GoalsListView()
                .tabItem { Label("Цели", systemImage: "target") }

            IdeasBoardView()
                .tabItem { Label("Идеи", systemImage: "lightbulb") }

            MoreMenuView()
                .tabItem { Label("Ещё", systemImage: "ellipsis") }
        }
    }
}

#Preview {
    RootTabView()
        .modelContainer(PreviewData.container)
}
