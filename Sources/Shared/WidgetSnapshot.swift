import Foundation

/// Снимок данных для виджетов: приложение пишет его в общий App Group,
/// виджет читает. Так виджету не нужен доступ к базе SwiftData.
struct WidgetSnapshot: Codable {
    var todayTitles: [String]
    var todayCount: Int
    var doneToday: Int
    var overdueCount: Int
    var habitProgress: Double
    var quote: String
    var updatedAt: Date
    /// Рефлексия недели: сколько полей заполнено из 11 (nil — недели ещё нет).
    var reflectionFilled: Int? = nil
    var nextPostTopic: String? = nil
    var nextPostPlatform: String? = nil
    var nextPostDate: Date? = nil
    var shoppingListName: String? = nil
    var shoppingOpen: Int = 0
    var shoppingTitles: [String] = []
    var petName: String? = nil
    var petOverdue: Int = 0
    var petLines: [String] = []
    /// Выпито сегодня с учётом напитков (мл) и цель на день.
    var waterMl: Int = 0
    var waterGoal: Int = 2000
    var weightKg: Double? = nil
    var weightDelta: Double? = nil
    var weightGoal: Double? = nil

    static let groupID = "group.com.stanislav.lifeos"
    private static let key = "widgetSnapshot"

    static let empty = WidgetSnapshot(todayTitles: [], todayCount: 0, doneToday: 0, overdueCount: 0, habitProgress: 0, quote: "", updatedAt: .now)

    static func load() -> WidgetSnapshot {
        guard let data = UserDefaults(suiteName: groupID)?.data(forKey: key),
              let value = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return .empty }
        return value
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.groupID)?.set(data, forKey: Self.key)
    }
}
