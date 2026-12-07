import Foundation
import SwiftData

/// Список покупок: цвет, вид (плитки / список), группировка и напоминание.
@Model
final class ShoppingList {
    var id: UUID = UUID()
    var name: String = ""
    var emoji: String = "🛒"
    var colorIndex: Int = 0
    var sortOrder: Int = 0
    var createdAt: Date = Date.now
    /// "tiles" или "list".
    var viewMode: String = "tiles"
    var groupByCategory: Bool = false
    /// "added", "name" или "category".
    var sortMode: String = "added"
    var reminder: Date?

    @Relationship(deleteRule: .cascade, inverse: \ShoppingItem.list)
    var items: [ShoppingItem]? = []

    init(name: String, colorIndex: Int = 0, emoji: String = "🛒") {
        self.id = UUID()
        self.name = name
        self.colorIndex = colorIndex
        self.emoji = emoji
        self.createdAt = .now
    }

    var allItems: [ShoppingItem] { items ?? [] }
    var openCount: Int { allItems.filter { !$0.isChecked }.count }
    var doneCount: Int { allItems.filter { $0.isChecked }.count }
    var progress: Double {
        let total = allItems.count
        return total == 0 ? 0 : Double(doneCount) / Double(total)
    }
}

/// Позиция в списке: название и значок хранятся в самой позиции, чтобы список не менялся вместе с каталогом.
@Model
final class ShoppingItem {
    var id: UUID = UUID()
    var key: String = ""
    var name: String = ""
    var emoji: String = "🛒"
    var categoryID: String = "other"
    var isFrozen: Bool = false
    var quantity: String = ""
    var note: String = ""
    var isChecked: Bool = false
    var addedAt: Date = Date.now
    var checkedAt: Date?
    var list: ShoppingList?

    init(product: ShopProduct, list: ShoppingList?) {
        self.id = UUID()
        self.key = product.key
        self.name = product.name
        self.emoji = product.emoji
        self.categoryID = product.categoryID
        self.isFrozen = product.frozen
        self.addedAt = .now
        self.list = list
    }
}

/// Свой товар пользователя: название, категория и своё фото.
@Model
final class CustomProduct {
    var id: UUID = UUID()
    var name: String = ""
    var categoryID: String = "other"
    var emoji: String = ""
    var photoData: Data?
    var createdAt: Date = Date.now

    init(name: String, categoryID: String) {
        self.id = UUID()
        self.name = name
        self.categoryID = categoryID
        self.createdAt = .now
    }

    var key: String { "my:" + id.uuidString }
}

/// Шаблон: набор товаров, который добавляется в список одним касанием. Элементы: «ключ|количество».
@Model
final class ShoppingTemplate {
    var id: UUID = UUID()
    var name: String = ""
    var items: [String] = []
    var createdAt: Date = Date.now

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = .now
    }
}

/// Рецепт: ингредиенты «ключ|количество» и шаги «ключ|текст» (ключ может быть пустым).
@Model
final class ShoppingRecipe {
    var id: UUID = UUID()
    var title: String = ""
    var photoData: Data?
    var ingredients: [String] = []
    var steps: [String] = []
    var createdAt: Date = Date.now

    init(title: String) {
        self.id = UUID()
        self.title = title
        self.createdAt = .now
    }
}

/// Счётчик использования товара: «недавние» и «вероятно, нужно».
@Model
final class ProductUsage {
    var key: String = ""
    var name: String = ""
    var count: Int = 0
    var lastUsed: Date = Date.now

    init(key: String, name: String) {
        self.key = key
        self.name = name
        self.count = 1
        self.lastUsed = .now
    }
}

/// Разбор строк «ключ|значение».
enum PipePair {
    static func split(_ raw: String) -> (String, String) {
        guard let i = raw.firstIndex(of: "|") else { return (raw, "") }
        return (String(raw[..<i]), String(raw[raw.index(after: i)...]))
    }

    static func join(_ a: String, _ b: String) -> String { a + "|" + b }
}
