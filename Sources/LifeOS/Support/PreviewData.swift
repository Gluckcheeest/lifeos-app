import Foundation
import SwiftData

/// In-memory model container with sample rows, used by SwiftUI previews only.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let schema = Schema([
            TaskItem.self,
            Goal.self,
            HabitDay.self,
            PersonalAssistant.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext

        let assistant = PersonalAssistant(
            name: "Стас",
            quote: "Будь себе светом. Будь себе тишиной. Будь себе опорой."
        )
        context.insert(assistant)

        let goal = Goal(title: "Запустить MVP Life OS", status: .inProgress, scope: .month, isFocus: true)
        context.insert(goal)

        let today = TaskItem(title: "Проверить дашборд", status: .notStarted, date: .now, goal: goal)
        let overdue = TaskItem(
            title: "Отправить отчёт ИП",
            status: .inProgress,
            date: Calendar.current.date(byAdding: .day, value: -2, to: .now),
            goal: goal
        )
        context.insert(today)
        context.insert(overdue)

        let habit = HabitDay(date: .now)
        habit.sport = true
        habit.reading = true
        context.insert(habit)

        try? context.save()
        return container
    }()
}
