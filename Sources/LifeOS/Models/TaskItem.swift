import Foundation
import SwiftData

/// "Задачи" (ТЗ §3.1) — the core unit of planning. Subtasks are modelled as
/// a self-relation; task-to-task blocking dependencies are deferred to a
/// later iteration (noted as an open item, not part of the Phase 1 scope).
@Model
final class TaskItem {
    var id: UUID
    var title: String
    var notes: String
    var statusRaw: String
    var date: Date?
    var complexityRaw: String?
    var tags: [String]
    var timeEstimateMinutes: Int?
    var createdAt: Date

    /// Задачи, которые блокируют эту (id; не связь, чтобы не усложнять CloudKit).
    var blockedByIDs: [UUID] = []

    /// Повтор: daily / weekdays / weekly / monthly (nil — не повторяется).
    var repeatRaw: String?

    /// Приоритет: 0 — нет, 1 — низкий, 2 — средний, 3 — высокий.
    var priority: Int = 0
    /// У даты есть время (иначе — весь день).
    var hasTime: Bool = false
    /// Напоминание: -1 — по умолчанию (в 9:00 / в момент), -2 — выключено, 0+ — за N минут до срока.
    var reminderMinutes: Int = -1
    /// Закреплена вверху списков.
    var isPinned: Bool = false

    var goal: Goal?

    /// "Идея / проект" (ТЗ §3.1) — link back to the Idea Bank (§3.3).
    var idea: Idea?

    /// "Сборы/подготовка к поездке" (ТЗ §4.5) — link back to a Trip.
    var trip: Trip?

    /// Связь с клиентом (Notion «Клиент»).
    var client: Client?
    var stage: String = ""
    static let stages = ["Идея", "План", "Подготовка", "В работе", "Проверка", "Готово"]

    @Relationship(deleteRule: .nullify)
    var parentTask: TaskItem?

    @Relationship(deleteRule: .cascade, inverse: \TaskItem.parentTask)
    var subtasks: [TaskItem] = []

    init(
        title: String,
        notes: String = "",
        status: TaskStatus = .notStarted,
        date: Date? = nil,
        complexity: TaskComplexity? = nil,
        tags: [String] = [],
        timeEstimateMinutes: Int? = nil,
        goal: Goal? = nil,
        idea: Idea? = nil,
        trip: Trip? = nil,
        parentTask: TaskItem? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.notes = notes
        self.statusRaw = status.rawValue
        self.date = date
        self.complexityRaw = complexity?.rawValue
        self.tags = tags
        self.timeEstimateMinutes = timeEstimateMinutes
        self.createdAt = .now
        self.goal = goal
        self.idea = idea
        self.trip = trip
        self.parentTask = parentTask
    }

    var status: TaskStatus {
        get { TaskStatus(rawValue: statusRaw) ?? .notStarted }
        set { statusRaw = newValue.rawValue }
    }

    var complexity: TaskComplexity? {
        get { complexityRaw.flatMap(TaskComplexity.init(rawValue:)) }
        set { complexityRaw = newValue?.rawValue }
    }

    /// `true` when `date` falls on the current calendar day (ТЗ §3.1, "Сегодня (формула)").
    var isToday: Bool {
        guard let date else { return false }
        return Calendar.current.isDateInToday(date)
    }

    /// Reproduces the Notion "Дедлайн (формула)" badge: today / tomorrow / overdue / on track.
    var deadlineBadge: DeadlineBadge {
        guard let date else { return .none }
        let calendar = Calendar.current
        if status.group == .complete { return .none }
        if calendar.isDateInToday(date) { return .today }
        if calendar.isDateInTomorrow(date) { return .tomorrow }
        if date < calendar.startOfDay(for: .now) { return .overdue }
        return .onTrack
    }
}


enum TaskRepeat: String, CaseIterable, Identifiable {
    case daily, weekdays, weekly, monthly, yearly
    var id: String { rawValue }
    var title: String {
        switch self {
        case .daily: return "Каждый день"
        case .weekdays: return "По будням"
        case .weekly: return "Каждую неделю"
        case .monthly: return "Каждый месяц"
        case .yearly: return "Каждый год"
        }
    }

    func next(after d: Date) -> Date {
        let cal = Calendar.current
        switch self {
        case .daily: return cal.date(byAdding: .day, value: 1, to: d) ?? d
        case .weekly: return cal.date(byAdding: .weekOfYear, value: 1, to: d) ?? d
        case .monthly: return cal.date(byAdding: .month, value: 1, to: d) ?? d
        case .yearly: return cal.date(byAdding: .year, value: 1, to: d) ?? d
        case .weekdays:
            var n = cal.date(byAdding: .day, value: 1, to: d) ?? d
            while cal.isDateInWeekend(n) { n = cal.date(byAdding: .day, value: 1, to: n) ?? n }
            return n
        }
    }
}

extension TaskItem {
    var repeatRule: TaskRepeat? {
        get { repeatRaw.flatMap(TaskRepeat.init(rawValue:)) }
        set { repeatRaw = newValue?.rawValue }
    }

    /// Отметить выполненной / вернуть. Повторяющаяся задача создаёт следующую.
    @MainActor func toggleDone(in context: ModelContext) {
        if status.group == .complete {
            status = .notStarted
        } else {
            status = .complete
            if let rule = repeatRule {
                let base = max(date ?? .now, Calendar.current.startOfDay(for: .now))
                var nextDate = rule.next(after: base)
                if hasTime, let original = date {
                    let t = Calendar.current.dateComponents([.hour, .minute], from: original)
                    nextDate = Calendar.current.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: nextDate) ?? nextDate
                }
                let copy = TaskItem(title: title, notes: notes, date: nextDate,
                                    complexity: complexity, tags: tags, timeEstimateMinutes: timeEstimateMinutes,
                                    goal: goal, idea: idea, trip: trip)
                copy.repeatRule = rule
                copy.priority = priority
                copy.hasTime = hasTime
                copy.reminderMinutes = reminderMinutes
                context.insert(copy)
                NotificationManager.shared.scheduleTask(copy)
            }
        }
        try? context.save()
    }
}

/// Приоритеты задач.
enum TaskPriority: Int, CaseIterable, Identifiable {
    case none = 0, low, medium, high
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .none: return "Нет"
        case .low: return "Низкий"
        case .medium: return "Средний"
        case .high: return "Высокий"
        }
    }
}

/// Варианты напоминания (минуты до срока).
enum ReminderChoice {
    static let options: [(minutes: Int, title: String)] = [
        (-2, "Без напоминания"),
        (-1, "Утром в 9:00"),
        (0, "В момент срока"),
        (5, "За 5 минут"),
        (30, "За 30 минут"),
        (60, "За 1 час"),
        (1440, "За 1 день")
    ]
    static func title(_ minutes: Int) -> String {
        options.first { $0.minutes == minutes }?.title ?? "За \(minutes) мин"
    }
}
