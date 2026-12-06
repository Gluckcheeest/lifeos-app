import Foundation
import SwiftData

/// Достижение: тип, дата, описание, сфера жизни (Notion «Достижения»).
@Model
final class Achievement {
    var id: UUID
    var title: String
    var typeRaw: String = ""
    var date: Date
    var details: String = ""
    var lifeArea: LifeArea?

    init(title: String, type: String = "", date: Date = .now, details: String = "", lifeArea: LifeArea? = nil) {
        self.id = UUID()
        self.title = title
        self.typeRaw = type
        self.date = date
        self.details = details
        self.lifeArea = lifeArea
    }

    static let types = ["Работа", "Спорт", "Учёба", "Финансы", "Личное", "Путешествие"]
}
