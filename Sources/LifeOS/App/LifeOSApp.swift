import SwiftUI
import SwiftData

@main
struct LifeOSApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            TaskItem.self,
            Goal.self,
            HabitDay.self,
            PersonalAssistant.self,
            Idea.self,
            Category.self,
            Resource.self,
            Book.self,
            LifeArea.self,
        ])

        // Phase 1 (ТЗ §7 "Синхронизация"): CloudKit sync across the user's own
        // devices via a private database. CloudKit requires a paid Apple
        // Developer account + a provisioned container; until that's set up,
        // ModelConfiguration falls back to a local-only store automatically
        // when no container is reachable, so this still runs in Simulator/CI.
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .private("iCloud.com.stanislav.lifeos")
        )

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            // CloudKit container not provisioned yet (e.g. in CI, or before the
            // Apple Developer account is set up) — fall back to a local store
            // so the app still launches instead of crashing.
            let localConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            return try! ModelContainer(for: schema, configurations: [localConfiguration])
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
