import SwiftUI

/// Phase 1 tab bar (ТЗ §6): Сегодня · Задачи · Цели · Привычки.
/// The remaining tabs (Идеи, Библиотека, Сферы жизни, CRM, Путешествия,
/// Файлы, Настройки) land in later phases per ТЗ §8.
struct RootTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Сегодня", systemImage: "sun.max") }

            TasksListView()
                .tabItem { Label("Задачи", systemImage: "checklist") }

            GoalsListView()
                .tabItem { Label("Цели", systemImage: "target") }

            HabitsTodayView()
                .tabItem { Label("Привычки", systemImage: "flame") }
        }
    }
}

#Preview {
    RootTabView()
        .modelContainer(PreviewData.container)
}
