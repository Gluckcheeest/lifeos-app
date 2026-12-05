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

enum TaskComplexity: String, Codable, CaseIterable, Identifiable {
    case large
    case medium
    case small

    var id: String { rawValue }

    var title: String {
        switch self {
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
        case .today: return .orange
        case .tomorrow: return .blue
        case .overdue: return .red
        case .onTrack: return .secondary
        case .none: return .clear
        }
    }
}
