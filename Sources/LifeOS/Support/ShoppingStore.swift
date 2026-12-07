import Foundation
import SwiftData

/// Операции над списками покупок: добавить, убрать, отметить, учёт частоты, разбор шаблонов.
enum ShoppingStore {
    static func product(for item: ShoppingItem, photos: [String: Data] = [:]) -> ShopProduct {
        ShopProduct(key: item.key, name: item.name, emoji: item.emoji, categoryID: item.categoryID,
                    frozen: item.isFrozen, photo: photos[item.key])
    }

    static func product(forKey key: String, customs: [CustomProduct]) -> ShopProduct? {
        if let p = ShoppingCatalog.byKey[key] { return p }
        if let c = customs.first(where: { $0.key == key }) { return shop(c) }
        return nil
    }

    static func shop(_ c: CustomProduct) -> ShopProduct {
        ShopProduct(key: c.key, name: c.name, emoji: c.emoji.isEmpty ? ShoppingCatalog.category(c.categoryID).emoji : c.emoji,
                    categoryID: c.categoryID, frozen: false, photo: c.photoData)
    }

    static func existing(_ product: ShopProduct, in list: ShoppingList) -> ShoppingItem? {
        list.allItems.first { $0.key == product.key }
    }

    /// Добавляет товар в список или убирает, если он уже там. Возвращает добавленную позицию.
    @discardableResult
    static func toggle(_ product: ShopProduct, in list: ShoppingList, context: ModelContext) -> ShoppingItem? {
        if let found = existing(product, in: list) {
            context.delete(found)
            try? context.save()
            return nil
        }
        return add(product, quantity: "", to: list, context: context)
    }

    @discardableResult
    @discardableResult
    static func add(_ product: ShopProduct, quantity: String, to list: ShoppingList, context: ModelContext) -> ShoppingItem {
        if let found = existing(product, in: list) {
            if found.isChecked { found.isChecked = false; found.checkedAt = nil }
            if !quantity.isEmpty { found.quantity = quantity }
            try? context.save()
            return found
        }
        let item = ShoppingItem(product: product, list: list)
        item.quantity = quantity
        context.insert(item)
        recordUse(product, context: context)
        try? context.save()
        return item
    }

    /// Свободный текст: если есть такой товар в каталоге, берём его, иначе обычная позиция без категории.
    @discardableResult
    static func addText(_ text: String, customs: [CustomProduct], to list: ShoppingList, context: ModelContext) -> ShoppingItem? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let pool = customs.map { shop($0) } + ShoppingCatalog.products
        if let match = pool.first(where: { $0.name.lowercased() == name.lowercased() }) {
            return add(match, quantity: "", to: list, context: context)
        }
        let p = ShopProduct(key: "text:" + name.lowercased(), name: name, emoji: "🛒", categoryID: "other")
        return add(p, quantity: "", to: list, context: context)
    }

    static func recordUse(_ product: ShopProduct, context: ModelContext) {
        let key = product.key
        let found = (try? context.fetch(FetchDescriptor<ProductUsage>(predicate: #Predicate<ProductUsage> { $0.key == key })))?.first
        if let found {
            found.count += 1
            found.lastUsed = .now
        } else {
            context.insert(ProductUsage(key: key, name: product.name))
        }
    }

    static func toggleChecked(_ item: ShoppingItem, context: ModelContext) {
        item.isChecked.toggle()
        item.checkedAt = item.isChecked ? .now : nil
        try? context.save()
    }

    static func clearChecked(_ list: ShoppingList, context: ModelContext) {
        for item in list.allItems where item.isChecked { context.delete(item) }
        try? context.save()
    }

    static func uncheckAll(_ list: ShoppingList) {
        for item in list.allItems { item.isChecked = false; item.checkedAt = nil }
    }

    /// Добавляет набор «ключ|количество» (шаблон или рецепт) в список.
    @discardableResult
    @discardableResult
    static func addAll(_ pairs: [String], to list: ShoppingList, customs: [CustomProduct], context: ModelContext) -> Int {
        var count = 0
        for raw in pairs {
            let (key, qty) = PipePair.split(raw)
            guard let p = product(forKey: key, customs: customs) else { continue }
            add(p, quantity: qty, to: list, context: context)
            count += 1
        }
        return count
    }

    /// Текст списка для «Поделиться».
    static func shareText(_ list: ShoppingList) -> String {
        var lines = ["🛒 " + list.name]
        for item in list.allItems.sorted(by: { $0.addedAt < $1.addedAt }) {
            let mark = item.isChecked ? "✅" : "▫️"
            let qty = item.quantity.isEmpty ? "" : " — " + item.quantity
            lines.append("\(mark) \(item.emoji) \(item.name)\(qty)")
        }
        return lines.joined(separator: "\n")
    }

    static func nextOrder(_ lists: [ShoppingList]) -> Int { (lists.map(\.sortOrder).max() ?? -1) + 1 }
}
