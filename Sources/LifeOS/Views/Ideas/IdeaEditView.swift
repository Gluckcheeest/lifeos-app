import SwiftUI
import SwiftData

/// Add/edit form for a single idea/project, including the "Задача" quick-add
/// button (ТЗ §3.3, §5.3) and the Impact/Effort 2×2 fields.
struct IdeaEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var goals: [Goal]
    @Query private var lifeAreas: [LifeArea]

    private let existingIdea: Idea?

    @State private var title: String
    @State private var status: IdeaStatus
    @State private var priority: PriorityLevel?
    @State private var impact: ImpactEffortLevel?
    @State private var effort: ImpactEffortLevel?
    @State private var source: IdeaSource?
    @State private var ideaDescription: String
    @State private var hypothesis: String
    @State private var problem: String
    @State private var successCriteria: String
    @State private var risks: String
    @State private var outcomes: String
    @State private var showOutcomes: Bool
    @State private var selectedGoal: Goal?
    @State private var selectedLifeArea: LifeArea?

    init(idea: Idea?) {
        self.existingIdea = idea
        _title = State(initialValue: idea?.title ?? "")
        _status = State(initialValue: idea?.status ?? .notStarted)
        _priority = State(initialValue: idea?.priority)
        _impact = State(initialValue: idea?.impact)
        _effort = State(initialValue: idea?.effort)
        _source = State(initialValue: idea?.source)
        _ideaDescription = State(initialValue: idea?.ideaDescription ?? "")
        _hypothesis = State(initialValue: idea?.hypothesis ?? "")
        _problem = State(initialValue: idea?.problem ?? "")
        _successCriteria = State(initialValue: idea?.successCriteria ?? "")
        _risks = State(initialValue: idea?.risks ?? "")
        _outcomes = State(initialValue: idea?.outcomes ?? "")
        _showOutcomes = State(initialValue: idea?.showOutcomes ?? false)
        _selectedGoal = State(initialValue: idea?.goal)
        _selectedLifeArea = State(initialValue: idea?.lifeArea)
    }

    var body: some View {
        Form {
            Section("Идея") {
                TextField("Название", text: $title)
                Picker("Статус", selection: $status) {
                    ForEach(IdeaStatus.allCases) { Text($0.title).tag($0) }
                }
                Picker("Приоритет", selection: $priority) {
                    Text("Не указан").tag(PriorityLevel?.none)
                    ForEach(PriorityLevel.allCases) { Text($0.title).tag(PriorityLevel?.some($0)) }
                }
                Picker("Источник идеи", selection: $source) {
                    Text("Не указан").tag(IdeaSource?.none)
                    ForEach(IdeaSource.allCases) { Text($0.title).tag(IdeaSource?.some($0)) }
                }
            }

            Section("Impact / Effort") {
                Picker("Влияние", selection: $impact) {
                    Text("Не указано").tag(ImpactEffortLevel?.none)
                    ForEach(ImpactEffortLevel.allCases) { Text($0.title).tag(ImpactEffortLevel?.some($0)) }
                }
                Picker("Усилия", selection: $effort) {
                    Text("Не указано").tag(ImpactEffortLevel?.none)
                    ForEach(ImpactEffortLevel.allCases) { Text($0.title).tag(ImpactEffortLevel?.some($0)) }
                }
            }

            Section("Связи") {
                Picker("Цель", selection: $selectedGoal) {
                    Text("Нет").tag(Goal?.none)
                    ForEach(goals) { Text($0.title).tag(Goal?.some($0)) }
                }
                Picker("Сфера жизни", selection: $selectedLifeArea) {
                    Text("Нет").tag(LifeArea?.none)
                    ForEach(lifeAreas) { Text($0.name).tag(LifeArea?.some($0)) }
                }
            }

            Section("Детали") {
                TextField("Описание / концепт", text: $ideaDescription, axis: .vertical)
                TextField("Гипотеза", text: $hypothesis, axis: .vertical)
                TextField("Проблема, которую решает", text: $problem, axis: .vertical)
                TextField("Критерии успеха", text: $successCriteria, axis: .vertical)
                TextField("Риски / зависимости", text: $risks, axis: .vertical)
            }

            if status == .complete {
                Section("Выводы") {
                    Toggle("Показать выводы", isOn: $showOutcomes)
                    if showOutcomes {
                        TextField("Что получилось / чему научились", text: $outcomes, axis: .vertical)
                    }
                }
            }

            if let existingIdea {
                Section("Задачи") {
                    ForEach(existingIdea.tasks) { task in
                        Text(task.title)
                    }
                    Button("Добавить задачу", action: { addTask(to: existingIdea) })
                }
            }
        }
        .navigationTitle(existingIdea == nil ? "Новая идея" : "Идея")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let idea = existingIdea ?? Idea(title: title)
        idea.title = title
        idea.status = status
        idea.priority = priority
        idea.impact = impact
        idea.effort = effort
        idea.source = source
        idea.ideaDescription = ideaDescription
        idea.hypothesis = hypothesis
        idea.problem = problem
        idea.successCriteria = successCriteria
        idea.risks = risks
        idea.outcomes = outcomes
        idea.showOutcomes = showOutcomes
        idea.goal = selectedGoal
        idea.lifeArea = selectedLifeArea

        if existingIdea == nil {
            modelContext.insert(idea)
        }
        try? modelContext.save()
        dismiss()
    }

    private func addTask(to idea: Idea) {
        let task = TaskItem(title: "Новая задача", idea: idea)
        modelContext.insert(task)
        try? modelContext.save()
    }
}

#Preview {
    NavigationStack {
        IdeaEditView(idea: nil)
    }
    .modelContainer(PreviewData.container)
}
