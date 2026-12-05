import Foundation
import SwiftData

/// "Привычки" (ТЗ §3.5) — one record per calendar day, created automatically
/// (or on demand) the first time that day is opened.
@Model
final class HabitDay {
    @Attribute(.unique) var dayKey: String // "yyyy-MM-dd", acts as the Notion "Date" key
    var date: Date

    var sport: Bool
    var waterWithLemon: Bool
    var journal: Bool
    var english: Bool
    var financeTracking: Bool
    var meditation: Bool
    var reading: Bool

    /// 1...5, or nil while the user hasn't set it yet ("редактировать" in the source).
    var energyLevel: Int?

    /// Free-form mood tags, e.g. "Спокойствие", "Усталость" — multi-select in the source.
    var moods: [String]

    init(date: Date) {
        let calendar = Calendar.current
        self.date = calendar.startOfDay(for: date)
        self.dayKey = HabitDay.key(for: date)
        self.sport = false
        self.waterWithLemon = false
        self.journal = false
        self.english = false
        self.financeTracking = false
        self.meditation = false
        self.reading = false
        self.energyLevel = nil
        self.moods = []
    }

    static func key(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    var checklistItems: [(title: String, isOn: Bool)] {
        [
            ("Спорт", sport),
            ("Вода с лимоном", waterWithLemon),
            ("Дневник", journal),
            ("Английский", english),
            ("Учёт финансов", financeTracking),
            ("Медитация", meditation),
            ("Чтение", reading),
        ]
    }

    /// % of the 7 daily checklist items completed (ТЗ §3.5, "Прогресс").
    var progress: Double {
        let done = checklistItems.filter(\.isOn).count
        return Double(done) / Double(checklistItems.count)
    }

    var isToday: Bool { Calendar.current.isDateInToday(date) }
    var isYesterday: Bool { Calendar.current.isDateInYesterday(date) }
}
