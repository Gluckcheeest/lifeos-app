import Foundation
import SwiftData

/// Удалённая задача в корзине. Хранится снимок, чтобы остальные запросы приложения не знали про удалённое.
@Model
final class TrashedTask {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var date: Date?
    var hasTime: Bool = false
    var tags: [String] = []
    var listName: String = "Входящие"
    var priority: Int = 0
    var reminderMinutes: Int = -1
    var repeatRaw: String?
    var repeatInterval: Int = 1
    var subtaskTitles: [String] = []
    var deletedAt: Date = Date()

    init() {}
}

/// Шаблон повторяющейся задачи: применяется к нужному дню одним касанием.
@Model
final class TaskTemplate {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var colorIndex: Int = 0
    var hasTime: Bool = false
    var timeMinutes: Int = 540
    var priority: Int = 0
    var tags: [String] = []
    var subtaskTitles: [String] = []
    var createdAt: Date = Date()

    init() {}
}

/// Корзина задач: удаление с возможностью вернуть в течение 14 дней.
enum TaskTrash {
    static let keepDays = 14

    @MainActor
    static func trash(_ task: TaskItem, in context: ModelContext) {
        NotificationManager.shared.scheduleTaskReminder(taskID: task.id, title: task.title, date: nil)
        if task.parentTask == nil {
            let snap = TrashedTask()
            snap.title = task.title
            snap.notes = task.notes
            snap.date = task.date
            snap.hasTime = task.hasTime
            snap.tags = task.tags
            snap.listName = task.listName
            snap.priority = task.priority
            snap.reminderMinutes = task.reminderMinutes
            snap.repeatRaw = task.repeatRaw
            snap.repeatInterval = task.repeatInterval
            snap.subtaskTitles = task.subtasks.sorted { $0.createdAt < $1.createdAt }.map { $0.title }
            context.insert(snap)
        }
        context.delete(task)
        try? context.save()
    }

    @MainActor
    static func restore(_ item: TrashedTask, in context: ModelContext) {
        let task = TaskItem(title: item.title, notes: item.notes, date: item.date, tags: item.tags)
        task.hasTime = item.hasTime
        task.listName = item.listName
        task.priority = item.priority
        task.reminderMinutes = item.reminderMinutes
        task.repeatRaw = item.repeatRaw
        task.repeatInterval = item.repeatInterval
        task.log("Восстановлена из корзины")
        context.insert(task)
        for text in item.subtaskTitles {
            context.insert(TaskItem(title: text, date: item.date, parentTask: task))
        }
        context.delete(item)
        try? context.save()
        NotificationManager.shared.scheduleTask(task)
    }

    @MainActor
    static func purgeExpired(in context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<TrashedTask>()) else { return }
        let limit = Calendar.current.date(byAdding: .day, value: -keepDays, to: .now) ?? .now
        var changed = false
        for item in all where item.deletedAt < limit {
            context.delete(item)
            changed = true
        }
        if changed { try? context.save() }
    }

    static func daysLeft(_ item: TrashedTask) -> Int {
        let passed = Calendar.current.dateComponents([.day], from: item.deletedAt, to: .now).day ?? 0
        return max(0, keepDays - passed)
    }
}

extension TaskTemplate {
    /// Создаёт задачу из шаблона на выбранный день.
    @MainActor
    @discardableResult
    func apply(to day: Date, in context: ModelContext) -> TaskItem {
        let cal = Calendar.current
        var when = cal.startOfDay(for: day)
        if hasTime {
            when = cal.date(bySettingHour: timeMinutes / 60, minute: timeMinutes % 60, second: 0, of: day) ?? when
        }
        let task = TaskItem(title: title, notes: notes, date: when, tags: tags)
        task.hasTime = hasTime
        task.priority = priority
        task.reminderMinutes = AppPrefs.defaultReminder
        context.insert(task)
        for text in subtaskTitles {
            context.insert(TaskItem(title: text, date: when, parentTask: task))
        }
        try? context.save()
        NotificationManager.shared.scheduleTask(task)
        return task
    }
}
