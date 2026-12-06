import Foundation
import SwiftData

/// "Сферы жизни" (ТЗ §4.2) — a life-balance wheel segment (Здоровье,
/// Финансы, Отношения, Карьера, ...), scored 0–10.
@Model
final class LifeArea {
    var id: UUID
    var name: String
    var score: Int // 0...10
    var isArchived: Bool
    var createdAt: Date
    var emoji: String = ""
    @Attribute(.externalStorage) var coverData: Data?
    var focus: String = ""
    var quickNotes: String = ""
    var answers: [String] = []

    @Relationship(deleteRule: .nullify, inverse: \Goal.lifeArea)
    var goals: [Goal] = []

    @Relationship(deleteRule: .nullify, inverse: \Book.lifeArea)
    var books: [Book] = []

    @Relationship(deleteRule: .nullify, inverse: \Idea.lifeArea)
    var ideas: [Idea] = []

    @Relationship(deleteRule: .nullify, inverse: \Achievement.lifeArea)
    var achievements: [Achievement] = []

    init(name: String, score: Int = 5, isArchived: Bool = false) {
        self.id = UUID()
        self.name = name
        self.score = min(max(score, 0), 10)
        self.isArchived = isArchived
        self.createdAt = .now
    }

    static let reflectionQuestions = [
        "Какие результаты у меня в этой сфере за последние 3–6 месяцев?",
        "Что планировалось, но не удалось реализовать? Почему?",
        "Что меня беспокоит или раздражает в этой сфере?",
        "Что для меня действительно важно в этой сфере?",
        "Соответствует ли то, что я делаю, тому, чего я хочу на самом деле?",
        "Что в этой сфере даёт мне энергию? А что забирает её или истощает?",
        "Как эта сфера влияет на мой общий уровень счастья?",
        "Что нужно изменить в первую очередь?"
    ]

    /// "Прогресс (Rollup)" — mean completion across linked goals (ТЗ §4.2).
    var progress: Double {
        guard !goals.isEmpty else { return 0 }
        return goals.map(\.progress).reduce(0, +) / Double(goals.count)
    }
}
