import Foundation
import SwiftData

/// Стартовый набор для нового пользователя: сферы жизни и категории ресурсов, как в шаблоне Notion.
/// Срабатывает один раз и только если данных ещё нет (после паузы, чтобы не дублировать данные из iCloud).
@MainActor
enum DefaultsSeeder {
    private static let flagKey = "defaultsSeeded"

    static func ensureDefaults(_ context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: flagKey) else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !UserDefaults.standard.bool(forKey: flagKey) else { return }

            let areaCount = (try? context.fetchCount(FetchDescriptor<LifeArea>())) ?? 0
            if areaCount == 0 {
                let areas = [("Саморазвитие", "🪴"), ("Здоровье", "🫀"), ("Блог", "☕️"), ("Творчество", "🍇"),
                             ("Спорт", "🚴‍♀️"), ("Путешествия", "🛫"), ("Работа / карьера", "🖥️"), ("Духовность", "🪬")]
                for (name, emoji) in areas {
                    let area = LifeArea(name: name, score: 5)
                    area.emoji = emoji
                    context.insert(area)
                }
            }
            let categoryCount = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
            if categoryCount == 0 {
                for name in ["Книги", "Статьи", "Видео", "Исследования", "Подкасты"] { context.insert(Category(name: name)) }
            }
            try? context.save()
            UserDefaults.standard.set(true, forKey: flagKey)
        }
    }
}
