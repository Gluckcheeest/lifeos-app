import Foundation
import SwiftData

/// «Заметки»: мысли по категориям, избранное, шаблон благодарности.
@Model
final class Note {
    var id: UUID
    var title: String
    var body: String = ""
    var category: String = ""
    var isFavorite: Bool = false
    var isPinned: Bool = false
    /// Когда заметку убрали в корзину; nil — заметка на месте.
    var trashedAt: Date? = nil
    var createdAt: Date

    init(title: String, body: String = "", category: String = "") {
        self.id = UUID()
        self.title = title
        self.body = body
        self.category = category
        self.createdAt = .now
    }

    static let trashDays = 30

    /// Папки, созданные пользователем, хранятся одной строкой через перевод строки.
    static func customFolders(_ raw: String) -> [String] {
        raw.split(separator: "\n").map { String($0) }.filter { !$0.isEmpty && !categories.contains($0) }
    }

    static let categories = ["Саморефлексия", "Бизнес-мысли", "Вдохновение", "Ежедневная благодарность"]
    static let gratitudeTemplate = "Сегодня я благодарю жизнь за:\n1. \n2. \n3. \n4. "
}

/// «Wishlist»: желанные вещи с категорией, ценой, ссылкой, фото и причиной архива.
@Model
final class WishItem {
    var id: UUID
    var title: String
    var category: String = ""
    var price: Double?
    var link: String = ""
    var notes: String = ""
    var date: Date
    @Attribute(.externalStorage) var photoData: Data?
    var isArchived: Bool = false
    var archiveReason: String = ""
    var priority: String = ""
    var store: String = ""
    var targetDate: Date?
    var savedAmount: Double = 0
    /// «Насколько хочу», 1...5.
    var wantLevel: Int = 3

    var savedProgress: Double {
        guard let price, price > 0 else { return 0 }
        return min(savedAmount / price, 1)
    }

    static let priorities = ["Мечта", "Высокий", "Средний", "Низкий"]

    init(title: String, category: String = "") {
        self.id = UUID()
        self.title = title
        self.category = category
        self.date = .now
    }

    static let categories = ["Канцелярия", "Книги", "Творчество", "Дом", "Одежда и аксессуары",
                             "Техника", "Красота и уход", "Обучение", "Подарки"]
    static let archiveReasons = ["Подарили", "Купил", "Неактуально"]
}
