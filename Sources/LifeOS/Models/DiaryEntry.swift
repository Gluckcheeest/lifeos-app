import Foundation
import SwiftData

/// Запись дневника за день: текст и настроение. Одна запись на дату.
@Model
final class DiaryEntry {
    var id: UUID = UUID()
    /// Ключ дня «гггг-мм-дд».
    var dayKey: String = ""
    var date: Date = Date()
    var text: String = ""
    /// 0 — не отмечено, 1…5 — от тяжёлого дня к лёгкому.
    var mood: Int = 0
    /// Фото дня (сжатый JPEG), хранится отдельным файлом.
    @Attribute(.externalStorage) var photo: Data? = nil
    var createdAt: Date = Date()

    init() {}

    static func key(for date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static let moodSymbols = ["cloud.heavyrain.fill", "cloud.fill", "cloud.sun.fill", "sun.max.fill", "sparkles"]
    static let moodTitles = ["Тяжело", "Пасмурно", "Ровно", "Хорошо", "Отлично"]
}
