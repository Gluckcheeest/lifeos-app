import Foundation
import SwiftData

/// Обратный отсчёт до события: Новый год, отпуск, концерт.
@Model
final class CountdownItem {
    var id: UUID = UUID()
    var title: String = ""
    var icon: String = "calendar"
    var date: Date = Date.now
    var createdAt: Date = Date.now

    init(title: String, icon: String = "calendar", date: Date = .now) {
        self.id = UUID()
        self.title = title
        self.icon = icon
        self.date = date
        self.createdAt = .now
    }

    /// Дней до события (отрицательное — уже прошло).
    var daysLeft: Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: date)).day ?? 0
    }

    var isPast: Bool { daysLeft < 0 }

    static let presets: [(String, String)] = [
        ("Новый год", "snowflake"), ("Отпуск", "airplane"), ("День рождения", "gift"),
        ("Концерт", "music.note"), ("Свадьба", "heart"), ("Экзамен", "graduationcap")
    ]
}

/// Фильм или сериал в списке «посмотреть».
@Model
final class WatchItem {
    var id: UUID = UUID()
    var title: String = ""
    /// movie или series
    var kind: String = "movie"
    /// planned, watching, done
    var status: String = "planned"
    var releaseDate: Date?
    /// 0 — без оценки, 1…5
    var rating: Int = 0
    var note: String = ""
    var createdAt: Date = Date.now

    init(title: String, kind: String = "movie") {
        self.id = UUID()
        self.title = title
        self.kind = kind
        self.createdAt = .now
    }

    var isSeries: Bool { kind == "series" }

    /// Дней до премьеры; nil, если даты нет или уже вышло.
    var daysToRelease: Int? {
        guard let releaseDate else { return nil }
        let cal = Calendar.current
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: releaseDate)).day ?? 0
        return d > 0 ? d : nil
    }

    static let statuses: [(String, String)] = [("planned", "Хочу"), ("watching", "Смотрю"), ("done", "Просмотрено")]
}
