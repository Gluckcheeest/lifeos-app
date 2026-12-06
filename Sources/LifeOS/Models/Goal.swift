import Foundation
import SwiftData

/// "Цели" (ТЗ §3.2) — a yearly or monthly goal, optionally tied to a
/// task list whose completion rolls up into `progress`.
@Model
final class Goal {
    var id: UUID
    var title: String
    var statusRaw: String
    var scopeRaw: String
    var isFocus: Bool
    var complexityRaw: String?
    var deadline: Date?
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.goal)
    var tasks: [TaskItem] = []

    /// "Сфера жизни" (ТЗ §3.2) — link to the life-balance wheel (§4.2).
    var lifeArea: LifeArea?
    @Attribute(.externalStorage) var coverData: Data?
    /// Промежуточные шаги: «1|текст» (готов) / «0|текст».
    var milestones: [String] = []

    @Relationship(deleteRule: .nullify, inverse: \Idea.goal)
    var ideas: [Idea] = []

    init(
        title: String,
        status: GoalStatus = .notStarted,
        scope: GoalScope = .month,
        isFocus: Bool = false,
        complexity: TaskComplexity? = nil,
        deadline: Date? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.statusRaw = status.rawValue
        self.scopeRaw = scope.rawValue
        self.isFocus = isFocus
        self.complexityRaw = complexity?.rawValue
        self.deadline = deadline
        self.createdAt = .now
    }

    var status: GoalStatus {
        get { GoalStatus(rawValue: statusRaw) ?? .notStarted }
        set { statusRaw = newValue.rawValue }
    }

    var scope: GoalScope {
        get { GoalScope(rawValue: scopeRaw) ?? .month }
        set { scopeRaw = newValue.rawValue }
    }

    var complexity: TaskComplexity? {
        get { complexityRaw.flatMap(TaskComplexity.init(rawValue:)) }
        set { complexityRaw = newValue?.rawValue }
    }

    /// Mirrors the Notion rollup: % of linked tasks whose status group is `.complete`.
    var progress: Double {
        guard !tasks.isEmpty else { return 0 }
        let done = tasks.filter { $0.status.group == .complete }.count
        return Double(done) / Double(tasks.count)
    }
}
