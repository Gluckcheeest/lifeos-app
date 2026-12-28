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
    /// Сколько минут в фокус-таймере потрачено на задачу.
    var focusMinutes: Int = 0
    /// Список («Входящие» по умолчанию).
    var listName: String = "Входящие"
    /// «Не буду делать» — закрыта без выполнения.
    var wontDo: Bool = false
    /// Журнал действий: «unixTime|текст».
    var activity: [String] = []
    /// Для повтора «свой»: каждые N дней.
    var repeatInterval: Int = 1
    /// Постоянное напоминание: повторяется несколько раз, пока не откроешь задачу.
    var persistentReminder: Bool = false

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
        self.reminderMinutes = AppPrefs.defaultReminder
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
    case daily, weekdays, weekly, monthly, yearly, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .daily: return "Каждый день"
        case .weekdays: return "По будням"
        case .weekly: return "Каждую неделю"
        case .monthly: return "Каждый месяц"
        case .yearly: return "Каждый год"
        case .custom: return "Свой интервал"
        }
    }

    func next(after d: Date, interval: Int = 1) -> Date {
        let cal = Calendar.current
        switch self {
        case .daily: return cal.date(byAdding: .day, value: 1, to: d) ?? d
        case .weekly: return cal.date(byAdding: .weekOfYear, value: 1, to: d) ?? d
        case .monthly: return cal.date(byAdding: .month, value: 1, to: d) ?? d
        case .yearly: return cal.date(byAdding: .year, value: 1, to: d) ?? d
        case .custom: return cal.date(byAdding: .day, value: max(1, interval), to: d) ?? d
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
            wontDo = false
            log("Возвращена в работу")
        } else {
            status = .complete
            wontDo = false
            log("Выполнена")
            if let rule = repeatRule {
                let base = max(date ?? .now, Calendar.current.startOfDay(for: .now))
                var nextDate = rule.next(after: base, interval: repeatInterval)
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
                copy.repeatInterval = repeatInterval
                copy.persistentReminder = persistentReminder
                copy.listName = listName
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

extension TaskItem {
    /// Дописывает запись в журнал действий.
    func log(_ text: String) {
        activity.append("\(Int(Date().timeIntervalSince1970))|\(text)")
        if activity.count > 60 { activity.removeFirst(activity.count - 60) }
    }

    var activityEntries: [(date: Date, text: String)] {
        activity.compactMap { line in
            guard let bar = line.firstIndex(of: "|"), let t = Double(line[line.startIndex..<bar]) else { return nil }
            return (Date(timeIntervalSince1970: t), String(line[line.index(after: bar)...]))
        }
    }

    /// Следующий невыполненный пункт чек-листа.
    var nextSubtask: TaskItem? {
        subtasks.sorted { $0.createdAt < $1.createdAt }.first { $0.status.group != .complete }
    }

    var repeatTitle: String? {
        guard let rule = repeatRule else { return nil }
        if rule == .custom { return "Каждые \(max(1, repeatInterval)) дн." }
        return rule.title
    }
}

/// Вложение к задаче (фото, голос, файл, скан). Данные во внешнем хранилище.
@Model
final class TaskAttachment {
    var id: UUID = UUID()
    var taskID: UUID = UUID()
    /// photo / scan / audio / file
    var kind: String = "file"
    var name: String = ""
    var createdAt: Date = Date()
    @Attribute(.externalStorage) var data: Data?

    init(taskID: UUID, kind: String, name: String, data: Data?) {
        self.id = UUID()
        self.taskID = taskID
        self.kind = kind
        self.name = name
        self.data = data
        self.createdAt = Date()
    }
}

enum TaskLists {
    static let defaults = ["Входящие", "Работа", "Личное", "Покупки"]
    static let storageKey = "taskLists"

    static func all(_ stored: String) -> [String] {
        let custom = stored.split(separator: ",").map { String($0) }.filter { !$0.isEmpty }
        var result = defaults
        for c in custom where !result.contains(c) { result.append(c) }
        return result
    }

    static func adding(_ name: String, to stored: String) -> String {
        let n = name.replacingOccurrences(of: ",", with: " ").trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, !all(stored).contains(n) else { return stored }
        return stored.isEmpty ? n : stored + "," + n
    }
}
