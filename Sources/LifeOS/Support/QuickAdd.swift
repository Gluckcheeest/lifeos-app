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
/// Понимает и живую речь: «Напомни через час проверить почту», «стоматолог в среду в 15».
enum QuickAddParser {
    /// Первое совпадение шаблона: вырезает его из строки и возвращает группы.
    private static func take(_ pattern: String, from work: inout String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = re.firstMatch(in: work, range: NSRange(work.startIndex..., in: work)),
              let whole = Range(m.range, in: work) else { return nil }
        var groups: [String] = []
        for i in 1..<max(m.numberOfRanges, 1) {
            if let r = Range(m.range(at: i), in: work) { groups.append(String(work[r]).lowercased()) } else { groups.append("") }
        }
        work.replaceSubrange(whole, with: " ")
        return groups
    }

    static func parse(_ text: String, defaultDate: Date? = .now) -> ParsedTask {
        let cal = Calendar.current
        var work = text
        _ = take(#"^\s*напомни(?:ть)?(?:\s+мне)?\s+"#, from: &work)

        // «через час», «через 30 минут», «через 3 дня», «через неделю»
        var relative: Date?
        if let g = take(#"через\s+(?:(\d+)\s*(мин\w*|час\w*|ч|дн\w*|день|дня|недел\w*)|(полчаса|час|день|неделю))"#, from: &work) {
            var minutes = 0
            if !g[2].isEmpty {
                switch g[2] {
                case "полчаса": minutes = 30
                case "час": minutes = 60
                case "день": minutes = 24 * 60
                default: minutes = 7 * 24 * 60
                }
            } else if let n = Int(g[0]) {
                let unit = g[1]
                if unit.hasPrefix("мин") { minutes = n }
                else if unit.hasPrefix("час") || unit == "ч" { minutes = n * 60 }
                else if unit.hasPrefix("дн") || unit.hasPrefix("ден") || unit == "дня" { minutes = n * 24 * 60 }
                else { minutes = n * 7 * 24 * 60 }
            }
            if minutes > 0 { relative = cal.date(byAdding: .minute, value: minutes, to: .now) }
        }

        // «в среду», «во вторник»
        var weekdayOffset: Int?
        if let g = take(#"\b(?:в|во)\s+(понедельник|вторник|среду|четверг|пятницу|субботу|воскресенье)\b"#, from: &work) {
            let map = ["воскресенье": 1, "понедельник": 2, "вторник": 3, "среду": 4, "четверг": 5, "пятницу": 6, "субботу": 7]
            if let target = map[g[0]] {
                let today = cal.component(.weekday, from: .now)
                let diff = (target - today + 7) % 7
                weekdayOffset = diff == 0 ? 7 : diff
            }
        }

        // «в 15», «в 5 вечера»
        var spokenHour: Int?
        if let g = take(#"\bв\s+(\d{1,2})(?:\s*час\w*)?(?:\s+(утра|вечера|дня|ночи))?(?![\d:])"#, from: &work), var h = Int(g[0]), (0...23).contains(h) {
            if (g[1] == "вечера" || g[1] == "дня") && h < 12 { h += 12 }
            spokenHour = h
        }

        let cleaned = work.split(separator: " ").joined(separator: " ")
        let original = cleaned.isEmpty ? text : cleaned

        var priority = 0
        var tags: [String] = []
        var dayOffset: Int?
        var time: (h: Int, m: Int)?
        var kept: [String] = []

        for word in original.split(separator: " ", omittingEmptySubsequences: true).map(String.init) {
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
        if title.isEmpty { title = original.isEmpty ? "Напоминание" : original }

        if dayOffset == nil, let weekdayOffset { dayOffset = weekdayOffset }
        if time == nil, let spokenHour { time = (spokenHour, 0) }

        var date = defaultDate
        if let relative {
            return ParsedTask(title: title, date: relative, hasTime: true, priority: priority, tags: tags)
        }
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
