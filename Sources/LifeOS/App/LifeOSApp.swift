import SwiftUI
import SwiftData

@main
struct LifeOSApp: App {
    var sharedModelContainer: ModelContainer = AppModelContainer.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage("onboardingDone") private var onboardingDone = false
    @AppStorage("appFont") private var appFont = "standard"

    var body: some Scene {
        WindowGroup {
            Group {
                if let scene = ShotMode.scene { ShotRootView(scene: scene) } else { AdaptiveRootView() }
            }
                .tint(DS.accent)
                .fontDesign(AppFont(rawValue: appFont)?.design)
                .fullScreenCover(isPresented: Binding(get: { !onboardingDone && !ShotMode.active }, set: { _ in })) { OnboardingView() }
                .preferredColorScheme(AppearanceChoice(rawValue: appearance)?.scheme)
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .onAppear {
                    NotificationManager.shared.requestAuthorizationIfNeeded()
                    WatchBridge.shared.start()
                    DemoSeeder.seedIfNeeded(AppModelContainer.shared.mainContext)
                    DefaultsSeeder.ensureDefaults(AppModelContainer.shared.mainContext)
                    if ShotMode.active { ShotSeeder.seed(AppModelContainer.shared.mainContext) }
                    WidgetSync.refresh(AppModelContainer.shared.mainContext)
                    TaskTrash.purgeExpired(in: AppModelContainer.shared.mainContext)
                    BadgeManager.refresh(AppModelContainer.shared.mainContext)
                    Task {
                        try? await Task.sleep(for: .seconds(6))
                        await MainActor.run { AutoBackup.runIfNeeded(AppModelContainer.shared.mainContext) }
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase != .active { WidgetSync.refresh(AppModelContainer.shared.mainContext) }
                    BadgeManager.refresh(AppModelContainer.shared.mainContext)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}

/// Builds the app's SwiftData schema/container. Shared by the app itself and
/// by App Intents (ТЗ §5 "Автоматизации" — Shortcuts/Siri), which run outside
/// the view hierarchy and need their own handle onto the same store.
enum AppModelContainer {
    static let schema = Schema([
        TaskItem.self,
        Goal.self,
        HabitDay.self,
        PersonalAssistant.self,
        Idea.self,
        ShoppingList.self,
        Pet.self,
        PetRecord.self,
        ShoppingItem.self,
        CustomProduct.self,
        ShoppingTemplate.self,
        ShoppingRecipe.self,
        ProductUsage.self,
        Category.self,
        Resource.self,
        Book.self,
        LifeArea.self,
        FileItem.self,
        Client.self,
        Payment.self,
        ClientReview.self,
        Achievement.self,
        WeeklyReflection.self,
        MonthlyReflection.self,
        Note.self,
        WishItem.self,
        AccessItem.self,
        Course.self,
        ContentPlatform.self,
        ContentItem.self,
        Trip.self,
        CustomHabit.self,
        TaskAttachment.self,
        Birthday.self,
        LastTimeItem.self,
        WaterEntry.self,
        WeightEntry.self,
        CountdownItem.self,
        WatchItem.self,
        StepDay.self,
        WalkRecord.self,
        TrashedTask.self,
        TaskTemplate.self, Plan12.self, DiaryEntry.self,
    ])

    /// Memoized so App Intents and the app's own `WindowGroup` share a single
    /// store instead of racing to open it twice.
    static let shared: ModelContainer = make()

    static func make() -> ModelContainer {
        // Phase 1 (ТЗ §7 "Синхронизация"): CloudKit sync across the user's own
        // devices via a private database. CloudKit requires a paid Apple
        // Developer account + a provisioned container; until that's set up,
        // ModelConfiguration falls back to a local-only store automatically
        // when no container is reachable, so this still runs in Simulator/CI.
        let cloudConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .private("iCloud.com.stanislav.lifeos")
        )

        do {
            return try ModelContainer(for: schema, configurations: [cloudConfiguration])
        } catch {
            // CloudKit container not provisioned yet (e.g. in CI, or before the
            // Apple Developer account is set up) — fall back to a local store
            // so the app still launches instead of crashing.
            let localConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            return try! ModelContainer(for: schema, configurations: [localConfiguration])
        }
    }
}

enum AppearanceChoice: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { self == .system ? "Авто" : (self == .light ? "Светлая" : "Тёмная") }
    var scheme: ColorScheme? { self == .system ? nil : (self == .light ? .light : .dark) }
}
