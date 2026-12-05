import Foundation
import SwiftData

/// "Банк идей" / Проекты (ТЗ §3.3) — the idea/project backlog, with an
/// Impact/Effort 2×2, a lifecycle timeline, and a post-mortem field.
@Model
final class Idea {
    var id: UUID
    var title: String
    var statusRaw: String
    var priorityRaw: String?
    var impactRaw: String?
    var effortRaw: String?
    var sourceRaw: String?
    var categories: [String]

    var ideaDescription: String
    var hypothesis: String
    var problem: String
    var potentialEffect: String
    var successCriteria: String
    var risks: String

    var dateAdded: Date
    var dateStarted: Date?
    var dateFinished: Date?

    var outcomes: String
    var showOutcomes: Bool

    var goal: Goal?
    var lifeArea: LifeArea?

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.idea)
    var tasks: [TaskItem] = []

    @Relationship(deleteRule: .nullify, inverse: \Resource.idea)
    var resources: [Resource] = []

    @Relationship(deleteRule: .nullify, inverse: \FileItem.idea)
    var files: [FileItem] = []

    init(
        title: String,
        status: IdeaStatus = .notStarted,
        priority: PriorityLevel? = nil,
        impact: ImpactEffortLevel? = nil,
        effort: ImpactEffortLevel? = nil,
        source: IdeaSource? = nil,
        categories: [String] = []
    ) {
        self.id = UUID()
        self.title = title
        self.statusRaw = status.rawValue
        self.priorityRaw = priority?.rawValue
        self.impactRaw = impact?.rawValue
        self.effortRaw = effort?.rawValue
        self.sourceRaw = source?.rawValue
        self.categories = categories
        self.ideaDescription = ""
        self.hypothesis = ""
        self.problem = ""
        self.potentialEffect = ""
        self.successCriteria = ""
        self.risks = ""
        self.dateAdded = .now
        self.outcomes = ""
        self.showOutcomes = false
    }

    var status: IdeaStatus {
        get { IdeaStatus(rawValue: statusRaw) ?? .notStarted }
        set { statusRaw = newValue.rawValue }
    }

    var priority: PriorityLevel? {
        get { priorityRaw.flatMap(PriorityLevel.init(rawValue:)) }
        set { priorityRaw = newValue?.rawValue }
    }

    var impact: ImpactEffortLevel? {
        get { impactRaw.flatMap(ImpactEffortLevel.init(rawValue:)) }
        set { impactRaw = newValue?.rawValue }
    }

    var effort: ImpactEffortLevel? {
        get { effortRaw.flatMap(ImpactEffortLevel.init(rawValue:)) }
        set { effortRaw = newValue?.rawValue }
    }

    var source: IdeaSource? {
        get { sourceRaw.flatMap(IdeaSource.init(rawValue:)) }
        set { sourceRaw = newValue?.rawValue }
    }

    /// "Прогресс" rollup — % of linked tasks completed (ТЗ §3.3).
    var progress: Double {
        guard !tasks.isEmpty else { return 0 }
        let done = tasks.filter { $0.status.group == .complete }.count
        return Double(done) / Double(tasks.count)
    }

    // MARK: Start / Stop / Finish (ТЗ §5.3 button actions)

    func start() {
        status = .inProgress
        if dateStarted == nil { dateStarted = .now }
    }

    func pause() {
        status = .onHold
    }

    func finish() {
        status = .complete
        dateFinished = .now
    }
}
