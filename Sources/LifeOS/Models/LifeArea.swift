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

    /// "Прогресс (Rollup)" — mean completion across linked goals (ТЗ §4.2).
    var progress: Double {
        guard !goals.isEmpty else { return 0 }
        return goals.map(\.progress).reduce(0, +) / Double(goals.count)
    }
}
