import Foundation
import SwiftData

/// "Категории" (ТЗ §3.6) — top-level grouping for the resource library
/// (Книги, Статьи, Видео, Исследования, Подкасты, ...).
@Model
final class Category {
    var id: UUID
    var name: String
    var createdAt: Date
    @Attribute(.externalStorage) var coverData: Data?

    @Relationship(deleteRule: .nullify, inverse: \Resource.category)
    var resources: [Resource] = []

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = .now
    }

    /// "Инфо" (ТЗ §3.6) — computed natively instead of read from the
    /// Notion formula, which couldn't be fetched through the API (§5.4).
    var infoText: String {
        let viewed = resources.filter { $0.status.group == .complete }.count
        return "Всего ресурсов: \(resources.count) / просмотрено: \(viewed)"
    }
}
