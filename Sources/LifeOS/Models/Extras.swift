import Foundation
import SwiftData

/// «Доступы»: сервисы, логины и пароли (хранятся только на устройстве / в личном iCloud).
@Model
final class AccessItem {
    var id: UUID
    var service: String
    var login: String = ""
    var password: String = ""
    var serviceType: String = ""
    var twoFactor: String = ""
    var accessVia: String = ""
    var website: String = ""
    var isCurrent: Bool = true
    var createdAt: Date

    init(service: String) {
        self.id = UUID()
        self.service = service
        self.createdAt = .now
    }

    static let twoFactorOptions = ["Нет", "SMS", "Приложение", "Почта"]
}

/// «Курсы»: обучение с датами, стоимостью и уроками.
@Model
final class Course {
    var id: UUID
    var title: String
    var statusRaw: String = "В процессе"
    var cost: Double?
    var startDate: Date?
    var endDate: Date?
    /// Уроки: «1|название» (пройден) / «0|название».
    var lessons: [String] = []
    /// Материалы к обучению: «1|название» (просмотрен) / «0|название».
    var materials: [String] = []
    var createdAt: Date

    init(title: String) {
        self.id = UUID()
        self.title = title
        self.createdAt = .now
    }

    /// Нормализованный статус (старые значения вроде «inProgress» считаем «В процессе»).
    var status: String { Course.statuses.contains(statusRaw) ? statusRaw : "В процессе" }

    var progress: Double {
        guard !lessons.isEmpty else { return 0 }
        return Double(lessons.filter { $0.hasPrefix("1|") }.count) / Double(lessons.count)
    }

    static let statuses = ["Не начат", "В процессе", "Завершён"]
}

/// «Платформы» контент-плана.
@Model
final class ContentPlatform {
    var id: UUID
    var name: String
    var link: String = ""
    var frequency: String = ""
    var notes: String = ""
    var strategy: String = ""
    var createdAt: Date

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = .now
    }
}

/// «Контент»: публикации по платформам со статусом и аналитикой.
@Model
final class ContentItem {
    var id: UUID
    var topic: String
    var platform: String = ""
    var contentType: String = ""
    var rubric: String = ""
    var status: String = "Идея"
    var publishDate: Date?
    var goal: String = ""
    var segment: String = ""
    var music: String = ""
    var postText: String = ""
    var scriptText: String = ""
    var hashtags: String = ""
    var reach: Int = 0
    var comments: Int = 0
    var shares: Int = 0
    var saves: Int = 0
    var followers: Int = 0
    var createdAt: Date

    init(topic: String) {
        self.id = UUID()
        self.topic = topic
        self.createdAt = .now
    }

    var conversion: Double { reach > 0 ? Double(followers) / Double(reach) * 100 : 0 }

    static let statuses = ["Идея", "В работе", "Готово", "Опубликовано"]
    static let types = ["Пост", "Reels", "Сторис", "Карусель", "Видео"]
}
