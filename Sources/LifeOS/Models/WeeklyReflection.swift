import Foundation
import SwiftData

/// «Рефлексии»: недельная практика Plus · Minus · Next, brain dump,
/// план недели, вопросы для поддержки, письмо-настройка и желания.
@Model
final class WeeklyReflection {
    var id: UUID
    var weekStart: Date
    var plus: String = ""
    var minus: String = ""
    var next: String = ""
    var brainDump: String = ""
    var weekPlan: String = ""
    var answers: [String] = []
    var freeWriting: String = ""
    var wishes: String = ""
    var createdAt: Date

    init(weekStart: Date) {
        self.id = UUID()
        self.weekStart = weekStart
        self.createdAt = .now
    }

    static let supportQuestions = [
        "Что я могу делать для своего состояния и вдохновения?",
        "Что на этой неделе давало мне энергию, а что её забирало?",
        "Соответствовали ли мои действия тому, что для меня действительно важно?",
        "Что меня сейчас тревожит или держит в напряжении, и могу ли я с этим что-то сделать?"
    ]

    static func monday(of date: Date) -> Date {
        var cal = Calendar.current
        cal.firstWeekday = 2
        return cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
    }

    /// Всего полей рефлексии (7 текстовых + 4 вопроса поддержки).
    static let totalFields = 11

    var filledCount: Int {
        ([plus, minus, next, brainDump, weekPlan, freeWriting, wishes] + answers)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }
}

/// Месячная рефлексия: оценка месяца, фокус и 6 вопросов.
@Model
final class MonthlyReflection {
    var id: UUID
    var monthStart: Date
    var score: Int = 0
    var focus: String = ""
    var answers: [String] = []
    var createdAt: Date

    init(monthStart: Date) {
        self.id = UUID()
        self.monthStart = monthStart
        self.createdAt = .now
    }

    static let questions = [
        "Что стало самым большим достижением этого месяца?",
        "С какими вызовами пришлось столкнуться и как я их преодолел?",
        "Анализ поставленных целей. Какие цели не выполнены и почему?",
        "Чему нового научился или что открыл о себе в этом месяце?",
        "Каким было эмоциональное состояние и прогресс по привычкам? Какой была продуктивность и что на неё влияло?",
        "Что я могу улучшить или изменить в следующем месяце, чтобы стать ближе к целям?"
    ]

    static func firstOfMonth(_ date: Date) -> Date {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: date)) ?? date
    }
}
