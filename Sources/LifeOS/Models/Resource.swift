import Foundation
import SwiftData

/// "Ресурсы" (ТЗ §3.6) — a single piece of content inside a category.
@Model
final class Resource {
    var id: UUID
    var title: String
    var author: String
    var urlString: String?
    var statusRaw: String
    var durationMinutes: Int?
    var language: String?
    var rating: Int? // 1...5
    var isFavorite: Bool
    var createdAt: Date

    var category: Category?
    var idea: Idea?

    init(
        title: String,
        author: String = "",
        urlString: String? = nil,
        status: ResourceStatus = .toWatch,
        durationMinutes: Int? = nil,
        language: String? = nil,
        rating: Int? = nil,
        isFavorite: Bool = false,
        category: Category? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.author = author
        self.urlString = urlString
        self.statusRaw = status.rawValue
        self.durationMinutes = durationMinutes
        self.language = language
        self.rating = rating
        self.isFavorite = isFavorite
        self.createdAt = .now
        self.category = category
    }

    var status: ResourceStatus {
        get { ResourceStatus(rawValue: statusRaw) ?? .toWatch }
        set { statusRaw = newValue.rawValue }
    }

    var url: URL? {
        urlString.flatMap(URL.init(string:))
    }
}
