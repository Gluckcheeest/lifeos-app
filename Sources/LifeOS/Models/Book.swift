import Foundation
import SwiftData

/// "Книги" (ТЗ §4.1).
@Model
final class Book {
    var id: UUID
    var title: String
    var author: String
    var genres: [String]
    var language: String?
    var progressRaw: String
    var rating: Int? // 1...5
    var finishedDate: Date?
    var createdAt: Date

    var lifeArea: LifeArea?

    init(
        title: String,
        author: String = "",
        genres: [String] = [],
        language: String? = nil,
        progress: BookProgress = .wishlist,
        rating: Int? = nil,
        finishedDate: Date? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.author = author
        self.genres = genres
        self.language = language
        self.progressRaw = progress.rawValue
        self.rating = rating
        self.finishedDate = finishedDate
        self.createdAt = .now
    }

    var progress: BookProgress {
        get { BookProgress(rawValue: progressRaw) ?? .wishlist }
        set { progressRaw = newValue.rawValue }
    }
}
