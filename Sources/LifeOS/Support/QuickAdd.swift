import Foundation

/// Результат разбора строки быстрого добавления.
struct ParsedTask {
    var title: String
    var date: Date?
    var hasTime: Bool
    var priority: Int
    var tags: [String]
}

/// Разбирает «Позвонить маме завтра 18:30 !3 #личное» в задачу:
/// `!1…!3` — приоритет, `#тег` — тег, «сегодня/завтра/послезавтра» и `ЧЧ:ММ` — срок.
enum QuickAddParser {
    static func parse(_ text: String, defaultDate: Date? = .now) -> ParsedTask {
        let cal = Calendar.current
        var priority = 0
        var tags: [String] = []
        var dayOffset: Int?
        var time: (h: Int, m: Int)?
        var kept: [String] = []

        for word in text.split(separator: " ", omittingEmptySubsequences: true).map(String.init) {
            let lw = word.lowercased()
            if lw.count == 2, lw.hasPrefix("!"), let n = Int(lw.dropFirst()), (1...3).contains(n) {
                priority = n
                continue
            }
            if lw.count > 1, lw.hasPrefix("#") {
                let key = String(lw.dropFirst())
                if let tag = TaskTag.all.first(where: { $0.name.lowercased().hasPrefix(key) }) {
                    if !tags.contains(tag.name) { tags.append(tag.name) }
                    continue
                }
            }
            switch lw {
            case "сегодня": dayOffset = 0; continue
            case "завтра": dayOffset = 1; continue
            case "послезавтра": dayOffset = 2; continue
            default: break
            }
            let parts = lw.split(separator: ":")
            if parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]), (0..<24).contains(h), (0..<60).contains(m) {
                time = (h, m)
                if kept.last?.lowercased() == "в" { kept.removeLast() }
                continue
            }
            kept.append(word)
        }

        var title = kept.joined(separator: " ")
        if title.isEmpty { title = text }

        var date = defaultDate
        if dayOffset != nil || time != nil {
            let start = cal.startOfDay(for: .now)
            date = cal.date(byAdding: .day, value: dayOffset ?? 0, to: start)
            if let time {
                date = cal.date(bySettingHour: time.h, minute: time.m, second: 0, of: date ?? start)
            }
        }
        return ParsedTask(title: title, date: date, hasTime: time != nil, priority: priority, tags: tags)
    }
}
