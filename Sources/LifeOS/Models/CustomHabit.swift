import Foundation
import SwiftData

/// Своя привычка (кроме базовых семи из Notion). Отметки хранятся как ключи дней «yyyy-MM-dd».
@Model
final class CustomHabit {
    var id: UUID = UUID()
    var title: String = ""
    var icon: String = "star.fill"
    var quote: String = ""
    var createdAt: Date = Date()
    var isArchived: Bool = false
    var doneKeys: [String] = []

    init(title: String, icon: String, quote: String = "") {
        self.id = UUID()
        self.title = title
        self.icon = icon
        self.quote = quote
        self.createdAt = Date()
    }

    func isDone(on date: Date) -> Bool { doneKeys.contains(HabitDay.key(for: date)) }

    func toggle(on date: Date) {
        let key = HabitDay.key(for: date)
        if let i = doneKeys.firstIndex(of: key) { doneKeys.remove(at: i) } else { doneKeys.append(key) }
    }

    /// Дней подряд до сегодня (сегодня без отметки серию не обрывает).
    var streak: Int {
        let cal = Calendar.current
        var date = cal.startOfDay(for: Date())
        if !isDone(on: date) { date = cal.date(byAdding: .day, value: -1, to: date) ?? date }
        var count = 0
        while isDone(on: date) {
            count += 1
            date = cal.date(byAdding: .day, value: -1, to: date) ?? date
        }
        return count
    }
}

/// Шаблоны привычек по категориям.
enum HabitTemplates {
    static let categories: [(name: String, items: [(title: String, icon: String)])] = [
        ("Популярное", [("Пить воду", "drop.fill"), ("Ранний подъём", "alarm.fill"), ("Прогулка", "figure.walk"), ("Читать 20 минут", "book.fill"), ("Без телефона перед сном", "moon.zzz.fill")]),
        ("Здоровье", [("Витамины", "pills.fill"), ("Растяжка", "figure.flexibility"), ("Лечь до 23:00", "bed.double.fill"), ("Есть овощи", "carrot.fill"), ("Чистить зубы вечером", "mouth.fill")]),
        ("Спорт", [("10 000 шагов", "shoeprints.fill"), ("Зарядка", "figure.run"), ("Тренировка", "dumbbell.fill"), ("Плавание", "figure.pool.swim"), ("Йога", "figure.mind.and.body")]),
        ("Ум", [("Медитация", "brain.head.profile"), ("Дневник благодарности", "heart.text.square.fill"), ("Учить слова", "character.book.closed.fill"), ("Планирование дня", "list.bullet.clipboard.fill"), ("Без соцсетей час", "iphone.slash")]),
        ("Жизнь", [("Порядок дома", "house.fill"), ("Позвонить близким", "phone.fill"), ("Откладывать деньги", "banknote.fill"), ("Полить цветы", "leaf.fill"), ("Гулять с собакой", "pawprint.fill")])
    ]

    static let icons: [String] = [
        "star.fill", "heart.fill", "flame.fill", "bolt.fill", "drop.fill", "leaf.fill", "book.fill", "pencil",
        "figure.run", "dumbbell.fill", "bed.double.fill", "sun.max.fill", "moon.fill", "cup.and.saucer.fill",
        "fork.knife", "pawprint.fill", "music.note", "paintbrush.fill", "camera.fill", "gamecontroller.fill",
        "briefcase.fill", "banknote.fill", "phone.fill", "house.fill"
    ]
}
