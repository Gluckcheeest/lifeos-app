import SwiftUI
import SwiftData

/// Шрифт интерфейса: системные дизайны без внешних файлов.
enum AppFont: String, CaseIterable, Identifiable {
    case standard, rounded, serif, mono

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "Стандартный"
        case .rounded: return "Округлый"
        case .serif: return "С засечками"
        case .mono: return "Моно"
        }
    }

    var design: Font.Design? {
        switch self {
        case .standard: return nil
        case .rounded: return .rounded
        case .serif: return .serif
        case .mono: return .monospaced
        }
    }

    static var current: AppFont {
        AppFont(rawValue: UserDefaults.standard.string(forKey: "appFont") ?? "") ?? .standard
    }
}

/// Как показывать задачи дня.
enum DayFormat: String, CaseIterable, Identifiable {
    case list, parts, timeline, chat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: return "Список"
        case .parts: return "Части дня"
        case .timeline: return "Таймлайн"
        case .chat: return "Чат"
        }
    }

    var icon: String {
        switch self {
        case .list: return "list.bullet"
        case .parts: return "sun.horizon"
        case .timeline: return "clock"
        case .chat: return "bubble.left.and.bubble.right"
        }
    }

    var hint: String {
        switch self {
        case .list: return "Все задачи подряд"
        case .parts: return "Утро, день, вечер"
        case .timeline: return "Задачи по часам"
        case .chat: return "Задачи как реплики"
        }
    }
}

/// Темы, из которых пользователь собирает главный экран.
enum HomeTopic: String, CaseIterable, Identifiable {
    case weather, birthdays, water, steps, lastTime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weather: return "Погода"
        case .birthdays: return "Дни рождения"
        case .water: return "Вода"
        case .steps: return "Шаги"
        case .lastTime: return "Последний раз"
        }
    }

    var icon: String {
        switch self {
        case .weather: return "cloud.sun.fill"
        case .birthdays: return "gift.fill"
        case .water: return "drop.fill"
        case .steps: return "figure.walk"
        case .lastTime: return "clock.arrow.circlepath"
        }
    }

    static let defaultSet = "birthdays,water,lastTime"

    static func set(from raw: String) -> Set<HomeTopic> {
        Set(raw.split(separator: ",").compactMap { HomeTopic(rawValue: String($0)) })
    }

    static func raw(from set: Set<HomeTopic>) -> String {
        HomeTopic.allCases.filter { set.contains($0) }.map(\.rawValue).joined(separator: ",")
    }
}

/// «Ничего не потеряется»: невыполненные задачи прошлых дней переезжают на сегодня.
enum CarryOver {
    @MainActor
    static func run(in context: ModelContext) {
        guard UserDefaults.standard.bool(forKey: "carryOver") else { return }
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: .now)
        guard let tasks = try? context.fetch(FetchDescriptor<TaskItem>()) else { return }
        var moved = 0
        for task in tasks {
            guard let date = task.date, date < startOfToday,
                  task.status.group != .complete, !task.wontDo, task.parentTask == nil else { continue }
            if task.hasTime {
                let t = cal.dateComponents([.hour, .minute], from: date)
                task.date = cal.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: .now)
            } else {
                task.date = startOfToday
            }
            moved += 1
        }
        if moved > 0 { try? context.save() }
    }
}
