import Foundation
import SwiftUI

/// Each status in Life OS belongs to one of three groups, mirroring the
/// three-group status fields used throughout the source Notion workspace
/// (ТЗ §5.1). The group drives sort order, colour, and rollup math.
enum StatusGroup: String, Codable, CaseIterable {
    case notStarted
    case inProgress
    case complete

    var title: String {
        switch self {
        case .notStarted: return "Не начато"
        case .inProgress: return "В процессе"
        case .complete: return "Выполнено"
        }
    }

    var color: Color {
        switch self {
        case .notStarted: return .secondary
        case .inProgress: return .blue
        case .complete: return .green
        }
    }
}

enum TaskStatus: String, Codable, CaseIterable, Identifiable {
    case notStarted
    case inProgress
    case onHold
    case complete

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .notStarted: return .notStarted
        case .inProgress, .onHold: return .inProgress
        case .complete: return .complete
        }
    }

    var title: String {
        switch self {
        case .notStarted: return "Не начато"
        case .inProgress: return "В работе"
        case .onHold: return "На паузе"
        case .complete: return "Выполнено"
        }
    }
}

extension TaskComplexity {
    var sortOrder: Int {
        switch self {
        case .stage: return 0
        case .large: return 1
        case .medium: return 2
        case .small: return 3
        }
    }
}

enum TaskComplexity: String, Codable, CaseIterable, Identifiable {
    case stage
    case large
    case medium
    case small

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stage: return "Этап"
        case .large: return "Крупная"
        case .medium: return "Средняя"
        case .small: return "Мелкая"
        }
    }
}

enum GoalScope: String, Codable, CaseIterable, Identifiable {
    case year
    case month

    var id: String { rawValue }

    var title: String {
        switch self {
        case .year: return "Год"
        case .month: return "Месяц"
        }
    }
}

enum GoalStatus: String, Codable, CaseIterable, Identifiable {
    case notStarted
    case inProgress
    case complete
    case notRelevant

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .notStarted: return .notStarted
        case .inProgress: return .inProgress
        case .complete, .notRelevant: return .complete
        }
    }

    var title: String {
        switch self {
        case .notStarted: return "Не начато"
        case .inProgress: return "В процессе"
        case .complete: return "Выполнено"
        case .notRelevant: return "Неактуально"
        }
    }
}

/// "Deadline" badge computed from a task's due date, mirroring the
/// Notion formula that could not be read back through the API (ТЗ §5.4).
enum DeadlineBadge: String {
    case today
    case tomorrow
    case overdue
    case onTrack
    case none

    var title: String {
        switch self {
        case .today: return "Сегодня"
        case .tomorrow: return "Завтра"
        case .overdue: return "Просрочено"
        case .onTrack: return "В срок"
        case .none: return ""
        }
    }

    var color: Color {
        switch self {
        case .today: return DS.accent
        case .tomorrow: return DS.blue
        case .overdue: return DS.red
        case .onTrack: return DS.inkSoft
        case .none: return .clear
        }
    }
}

// MARK: - Банк идей / Проекты (ТЗ §3.3)

enum IdeaStatus: String, Codable, CaseIterable, Identifiable {
    case notStarted
    case inProgress
    case onHold
    case complete
    case notRelevant

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .notStarted: return .notStarted
        case .inProgress, .onHold: return .inProgress
        case .complete, .notRelevant: return .complete
        }
    }

    var title: String {
        switch self {
        case .notStarted: return "Не начато"
        case .inProgress: return "В работе"
        case .onHold: return "На паузе"
        case .complete: return "Выполнено"
        case .notRelevant: return "Неактуально"
        }
    }
}

enum PriorityLevel: String, Codable, CaseIterable, Identifiable {
    case high
    case medium
    case low

    var id: String { rawValue }

    var title: String {
        switch self {
        case .high: return "Высокий"
        case .medium: return "Средний"
        case .low: return "Низкий"
        }
    }

    var emoji: String {
        switch self {
        case .high: return "❤️"
        case .medium: return "🧡"
        case .low: return "💚"
        }
    }
}

/// Used for both "Влияние" and "Усилия" on an idea — the two axes of the
/// Impact/Effort 2×2 matrix (ТЗ §3.3).
enum ImpactEffortLevel: String, Codable, CaseIterable, Identifiable {
    case high
    case medium
    case low

    var id: String { rawValue }

    var title: String {
        switch self {
        case .high: return "Высокий"
        case .medium: return "Средний"
        case .low: return "Низкий"
        }
    }
}

enum IdeaSource: String, Codable, CaseIterable, Identifiable {
    case ideas
    case articles
    case books
    case socialNetworks
    case selfObservation
    case otherPeople

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ideas: return "Идеи"
        case .articles: return "Статьи"
        case .books: return "Книги"
        case .socialNetworks: return "Соц. сети"
        case .selfObservation: return "Собственное наблюдение"
        case .otherPeople: return "Другие люди"
        }
    }
}

// MARK: - Ресурсы (ТЗ §3.6)

enum ResourceStatus: String, Codable, CaseIterable, Identifiable {
    case toWatch
    case inProgress
    case complete
    case notRelevant

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .toWatch: return .notStarted
        case .inProgress: return .inProgress
        case .complete, .notRelevant: return .complete
        }
    }

    var title: String {
        switch self {
        case .toWatch: return "К просмотру"
        case .inProgress: return "В процессе"
        case .complete: return "Завершено"
        case .notRelevant: return "Неактуально"
        }
    }
}

// MARK: - Книги (ТЗ §4.1)

enum BookProgress: String, Codable, CaseIterable, Identifiable {
    case wishlist
    case reading
    case finished

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .wishlist: return .notStarted
        case .reading: return .inProgress
        case .finished: return .complete
        }
    }

    var title: String {
        switch self {
        case .wishlist: return "Вишлист"
        case .reading: return "Читаю"
        case .finished: return "Прочитано"
        }
    }
}
