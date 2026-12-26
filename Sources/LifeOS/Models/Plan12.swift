import Foundation
import SwiftData

/// План на 12 недель: видение, повторяющиеся действия и недельный разбор.
@Model
final class Plan12 {
    var id: UUID = UUID()
    var title: String = ""
    var vision: String = ""
    var startDate: Date = Date()
    /// Действия, которые повторяются каждую неделю.
    var tactics: [String] = []
    /// Отметки «неделя|номер действия».
    var checks: [String] = []
    /// Разбор недель «неделя|текст».
    var reviews: [String] = []
    var createdAt: Date = Date()

    init() {}

    static let weeks = 12

    var endDate: Date {
        Calendar.current.date(byAdding: .day, value: Plan12.weeks * 7, to: startDate) ?? startDate
    }

    /// Текущая неделя от 1 до 12; 0 — ещё не началось, 13 — уже закончилось.
    var currentWeek: Int {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: startDate), to: cal.startOfDay(for: Date())).day ?? 0
        if days < 0 { return 0 }
        return min(days / 7 + 1, Plan12.weeks + 1)
    }

    func isDone(week: Int, tactic: Int) -> Bool { checks.contains("\(week)|\(tactic)") }

    func toggle(week: Int, tactic: Int) {
        let key = "\(week)|\(tactic)"
        if let i = checks.firstIndex(of: key) { checks.remove(at: i) } else { checks.append(key) }
    }

    func score(week: Int) -> Double {
        guard !tactics.isEmpty else { return 0 }
        let done = tactics.indices.filter { isDone(week: week, tactic: $0) }.count
        return Double(done) / Double(tactics.count)
    }

    /// Средний результат по уже начатым неделям.
    var overall: Double {
        let upTo = min(max(currentWeek, 1), Plan12.weeks)
        let all = (1...upTo).map { score(week: $0) }
        return all.reduce(0, +) / Double(all.count)
    }

    func review(week: Int) -> String {
        let prefix = "\(week)|"
        guard let line = reviews.first(where: { $0.hasPrefix(prefix) }) else { return "" }
        return String(line.dropFirst(prefix.count))
    }

    func setReview(week: Int, text: String) {
        let prefix = "\(week)|"
        reviews.removeAll { $0.hasPrefix(prefix) }
        if !text.isEmpty { reviews.append(prefix + text) }
    }
}
