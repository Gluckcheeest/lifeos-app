import AppIntents
import SwiftData
import Foundation

/// Shortcuts/Siri surface (ТЗ §5 "Автоматизации и бизнес-логика",
/// "интеграция с Shortcuts/Siri"). Each intent opens the shared SwiftData
/// container directly, since intents can run without the app's UI on screen.

struct AddTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Добавить задачу в Aurova"
    static var description = IntentDescription("Быстро создаёт новую задачу без открытия приложения.")

    @Parameter(title: "Название задачи")
    var title_: String

    @Parameter(title: "Срок", kind: .date, requestValueDialog: "На какую дату?")
    var date: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("Добавить задачу «\(\.$title_)»")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ModelContext(AppModelContainer.shared)
        let task = TaskItem(title: title_, date: date)
        context.insert(task)
        try? context.save()
        NotificationManager.shared.scheduleTask(task)
        return .result(dialog: "Добавил задачу «\(title_)»")
    }
}

struct TodaysTasksIntent: AppIntent {
    static var title: LocalizedStringResource = "Что у меня сегодня — Aurova"
    static var description = IntentDescription("Озвучивает список незавершённых задач на сегодня.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ModelContext(AppModelContainer.shared)
        let descriptor = FetchDescriptor<TaskItem>()
        let allTasks = (try? context.fetch(descriptor)) ?? []
        let todays = allTasks.filter { $0.isToday && $0.status.group != .complete }

        guard !todays.isEmpty else {
            return .result(dialog: "На сегодня задач нет.")
        }
        let list = todays.map(\.title).joined(separator: ", ")
        return .result(dialog: "На сегодня: \(list)")
    }
}

struct AddIdeaIntent: AppIntent {
    static var title: LocalizedStringResource = "Добавить идею в банк идей"
    static var description = IntentDescription("Быстро сохраняет новую идею в Банк идей.")

    @Parameter(title: "Название идеи")
    var title_: String

    static var parameterSummary: some ParameterSummary {
        Summary("Добавить идею «\(\.$title_)»")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ModelContext(AppModelContainer.shared)
        let idea = Idea(title: title_)
        context.insert(idea)
        try? context.save()
        return .result(dialog: "Добавил идею «\(title_)» в банк идей")
    }
}

struct LifeOSShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Добавь задачу в \(.applicationName)",
                "Новая задача в \(.applicationName)"
            ],
            shortTitle: "Добавить задачу",
            systemImageName: "checklist"
        )
        AppShortcut(
            intent: TodaysTasksIntent(),
            phrases: [
                "Что у меня сегодня в \(.applicationName)",
                "Задачи на сегодня в \(.applicationName)"
            ],
            shortTitle: "Задачи на сегодня",
            systemImageName: "sun.max"
        )
        AppShortcut(
            intent: AddIdeaIntent(),
            phrases: [
                "Добавь идею в \(.applicationName)",
                "Новая идея в \(.applicationName)"
            ],
            shortTitle: "Добавить идею",
            systemImageName: "lightbulb"
        )
        AppShortcut(
            intent: GenerateTaskWallpaperIntent(),
            phrases: [
                "Обои с задачами в \(.applicationName)",
                "Создай обои в \(.applicationName)"
            ],
            shortTitle: "Обои с задачами",
            systemImageName: "iphone.gen3"
        )
    }
}

// MARK: - Обои с задачами

import UIKit
import UniformTypeIdentifiers

struct GenerateTaskWallpaperIntent: AppIntent {
    static var title: LocalizedStringResource = "Создать обои с задачами"
    static var description = IntentDescription("Рисует картинку с задачами на сегодня. Дальше её можно поставить на экран блокировки действием «Установить обои».")

    @Parameter(title: "Свой фон", supportedTypeIdentifiers: ["public.image"])
    var background: IntentFile?

    static var parameterSummary: some ParameterSummary {
        Summary("Создать обои с задачами, фон: \(\.$background)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let style = UserDefaults.standard.string(forKey: "wallpaperStyle") ?? "tasks"
        var photo: UIImage?
        if let data = background?.data { photo = UIImage(data: data) }
        let titles = WallpaperRenderer.todayTitles()
        guard let image = WallpaperRenderer.image(titles: titles, style: style, background: photo),
              let png = image.pngData() else {
            throw WallpaperError.failed
        }
        let file = IntentFile(data: png, filename: "Aurova-wallpaper.png", type: .png)
        return .result(value: file)
    }
}

enum WallpaperError: Error { case failed }
