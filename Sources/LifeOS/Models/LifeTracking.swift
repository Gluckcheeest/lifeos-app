import Foundation
import SwiftData

/// Знак зодиака по дате.
struct Zodiac {
    let glyph: String
    let name: String

    static func of(day: Int, month: Int) -> Zodiac {
        func z(_ g: String, _ n: String) -> Zodiac { Zodiac(glyph: g + "\u{FE0E}", name: n) }
        switch (month, day) {
        case (3, 21...), (4, ...19): return z("\u{2648}", "Овен")
        case (4, 20...), (5, ...20): return z("\u{2649}", "Телец")
        case (5, 21...), (6, ...20): return z("\u{264A}", "Близнецы")
        case (6, 21...), (7, ...22): return z("\u{264B}", "Рак")
        case (7, 23...), (8, ...22): return z("\u{264C}", "Лев")
        case (8, 23...), (9, ...22): return z("\u{264D}", "Дева")
        case (9, 23...), (10, ...22): return z("\u{264E}", "Весы")
        case (10, 23...), (11, ...21): return z("\u{264F}", "Скорпион")
        case (11, 22...), (12, ...21): return z("\u{2650}", "Стрелец")
        case (12, 22...), (1, ...19): return z("\u{2651}", "Козерог")
        case (1, 20...), (2, ...18): return z("\u{2652}", "Водолей")
        default: return z("\u{2653}", "Рыбы")
        }
    }
}

/// «Дни рождения»: день и месяц обязательны, год — по желанию.
@Model
final class Birthday {
    var id: UUID = UUID()
    var name: String = ""
    var day: Int = 1
    var month: Int = 1
    /// 0 — год неизвестен.
    var year: Int = 0
    var remind: Bool = true
    var contactID: String = ""
    var note: String = ""
    var createdAt: Date = Date.now

    init(name: String, day: Int, month: Int, year: Int = 0) {
        self.id = UUID()
        self.name = name
        self.day = day
        self.month = month
        self.year = year
        self.createdAt = .now
    }

    var zodiac: Zodiac { Zodiac.of(day: day, month: month) }

    /// Ближайшее наступление (сегодня считается).
    var nextDate: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let thisYear = cal.component(.year, from: today)
        for y in [thisYear, thisYear + 1, thisYear + 2, thisYear + 4] {
            var comps = DateComponents(year: y, month: month, day: day)
            comps.hour = 0
            if let d = cal.date(from: comps), cal.component(.month, from: d) == month, d >= today { return d }
        }
        return today
    }

    var daysLeft: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: nextDate).day ?? 0
    }

    /// Сколько исполнится (nil, если год не указан).
    var turning: Int? {
        guard year > 0 else { return nil }
        return Calendar.current.component(.year, from: nextDate) - year
    }

    var dateText: String {
        let months = ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]
        return "\(day) \(months[max(0, min(11, month - 1))])"
    }

    var whenText: String {
        switch daysLeft {
        case 0: return "Сегодня"
        case 1: return "Завтра"
        case 2: return "Послезавтра"
        default: return "Через \(daysLeft) \(PetStore.plural(daysLeft, "день", "дня", "дней"))"
        }
    }
}

/// «Когда был последний раз»: стрижка, дантист, замена масла…
@Model
final class LastTimeItem {
    var id: UUID = UUID()
    var title: String = ""
    var icon: String = "clock.arrow.circlepath"
    var lastDate: Date = Date.now
    /// Через сколько дней напомнить (0 — не напоминать).
    var remindEveryDays: Int = 0
    /// Режим «без этого»: считаем дни подряд с даты старта (бросил курить, не ем сладкое).
    var isStreak: Bool = false
    var createdAt: Date = Date.now

    init(title: String, icon: String, lastDate: Date = .now, remindEveryDays: Int = 0) {
        self.id = UUID()
        self.title = title
        self.icon = icon
        self.lastDate = lastDate
        self.remindEveryDays = remindEveryDays
        self.createdAt = .now
    }

    var daysSince: Int {
        max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: lastDate), to: Calendar.current.startOfDay(for: .now)).day ?? 0)
    }

    var isDue: Bool { !isStreak && remindEveryDays > 0 && daysSince >= remindEveryDays }

    static let milestones = [1, 3, 7, 14, 30, 60, 100, 180, 365, 500, 1000, 2000]

    /// Ближайшая «веха» для режима «без этого».
    var nextMilestone: Int? { Self.milestones.first { $0 > daysSince } }
    var prevMilestone: Int { Self.milestones.last { $0 <= daysSince } ?? 0 }
    var daysText: String { "\(daysSince) \(PetStore.plural(daysSince, "день", "дня", "дней"))" }

    /// «3 недели назад», «4 месяца назад».
    var agoText: String {
        let d = daysSince
        if d == 0 { return "Сегодня" }
        if d == 1 { return "Вчера" }
        if d < 14 { return "\(d) \(PetStore.plural(d, "день", "дня", "дней")) назад" }
        if d < 60 { let w = d / 7; return "\(w) \(PetStore.plural(w, "неделя", "недели", "недель")) назад" }
        if d < 730 { let m = d / 30; return "\(m) \(PetStore.plural(m, "месяц", "месяца", "месяцев")) назад" }
        let y = d / 365
        return "\(y) \(PetStore.plural(y, "год", "года", "лет")) назад"
    }

    static let presets: [(String, String)] = [
        ("Стрижка", "scissors"), ("Дантист", "cross.case"), ("Замена масла", "car"),
        ("Уборка", "sparkles"), ("Анализы", "drop"), ("Звонок маме", "phone"),
        ("Смена постельного", "bed.double"), ("Полив цветов", "leaf")
    ]

    static let streakPresets: [(String, String)] = [
        ("Не курю", "nosign"), ("Без сладкого", "birthday.cake"), ("Без алкоголя", "wineglass"),
        ("Без соцсетей", "iphone.slash"), ("Без фастфуда", "fork.knife")
    ]
}

/// Выпитое за день: вода, чай, кофе, сок.
@Model
final class WaterEntry {
    var id: UUID = UUID()
    var amount: Int = 250
    var kind: String = "water"
    var date: Date = Date.now

    init(amount: Int, kind: String, date: Date = .now) {
        self.id = UUID()
        self.amount = amount
        self.kind = kind
        self.date = date
    }

    /// Примерный коэффициент: сколько мл напитка засчитывается как вода.
    static func factor(_ kind: String) -> Double {
        switch kind {
        case "tea": return 0.9
        case "juice": return 0.85
        case "coffee": return 0.8
        default: return 1
        }
    }

    var effective: Double { Double(amount) * WaterEntry.factor(kind) }
}

enum DrinkKind: String, CaseIterable, Identifiable {
    case water, coffee, tea, juice
    var id: String { rawValue }
    var title: String {
        switch self { case .water: return "Вода"; case .coffee: return "Кофе"; case .tea: return "Чай"; case .juice: return "Сок" }
    }
    var icon: String {
        switch self { case .water: return "drop.fill"; case .coffee: return "cup.and.saucer.fill"; case .tea: return "mug.fill"; case .juice: return "wineglass.fill" }
    }
    var defaultAmount: Int {
        switch self { case .water: return 250; case .coffee: return 200; case .tea: return 300; case .juice: return 200 }
    }
}
