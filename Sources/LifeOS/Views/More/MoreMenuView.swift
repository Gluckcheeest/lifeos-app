import SwiftUI

/// "Ещё" tab (ТЗ §6) — entry point for the modules that don't fit in the
/// main tab bar: Привычки, Библиотека, Сферы жизни, Настройки. CRM,
/// Путешествия and Файлы land here too once Phase 3 ships.
struct MoreMenuView: View {
    @AppStorage("crmEnabled") private var crmEnabled = false

    var body: some View {
        NavigationStack {
            List {
                NavigationLink(value: MoreDestination.habits) {
                    Label("Привычки", systemImage: "flame")
                }
                NavigationLink(value: MoreDestination.library) {
                    Label("Библиотека", systemImage: "books.vertical")
                }
                NavigationLink(value: MoreDestination.lifeAreas) {
                    Label("Сферы жизни", systemImage: "chart.pie")
                }
                NavigationLink(value: MoreDestination.files) {
                    Label("Файлы", systemImage: "folder")
                }
                NavigationLink(value: MoreDestination.trips) {
                    Label("Путешествия", systemImage: "airplane")
                }
                if crmEnabled {
                    NavigationLink(value: MoreDestination.crm) {
                        Label("CRM", systemImage: "person.2")
                    }
                }
                NavigationLink(value: MoreDestination.settings) {
                    Label("Настройки", systemImage: "gearshape")
                }
            }
            .navigationTitle("Ещё")
            .navigationDestination(for: MoreDestination.self) { destination in
                switch destination {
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
    }
}

private enum MoreDestination: Hashable {
    case habits
    case library
    case lifeAreas
    case files
    case trips
    case crm
    case settings
}

#Preview {
    MoreMenuView()
        .modelContainer(PreviewData.container)
}
