import SwiftUI
import SwiftData

/// "Цели" (ТЗ §3.2, §6) — list with a progress bar per card and a focus star.
struct GoalsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Goal.deadline) private var goals: [Goal]
    @State private var isPresentingNewGoal = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(goals) { goal in
                    GoalRow(goal: goal)
                }
                .onDelete(perform: deleteGoals)
            }
            .navigationTitle("Цели")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { isPresentingNewGoal = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewGoal) {
                NavigationStack {
                    GoalEditView(goal: nil)
                }
            }
        }
    }

    private func deleteGoals(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(goals[index])
        }
        try? modelContext.save()
    }
}

private struct GoalRow: View {
    let goal: Goal

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if goal.isFocus {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                }
                Text(goal.title).font(.headline)
                Spacer()
                Text(goal.scope.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: goal.progress)
            HStack {
                Text(goal.status.title)
                    .font(.caption)
                    .foregroundStyle(goal.status.group.color)
                Spacer()
                if let deadline = goal.deadline {
                    Text(deadline.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Add/edit form for a single goal.
struct GoalEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var lifeAreas: [LifeArea]

    private let existingGoal: Goal?

    @State private var title: String
    @State private var status: GoalStatus
    @State private var scope: GoalScope
    @State private var isFocus: Bool
    @State private var complexity: TaskComplexity?
    @State private var deadline: Date
    @State private var hasDeadline: Bool
    @State private var selectedLifeArea: LifeArea?

    init(goal: Goal?) {
        self.existingGoal = goal
        _title = State(initialValue: goal?.title ?? "")
        _status = State(initialValue: goal?.status ?? .notStarted)
        _scope = State(initialValue: goal?.scope ?? .month)
        _isFocus = State(initialValue: goal?.isFocus ?? false)
        _complexity = State(initialValue: goal?.complexity)
        _deadline = State(initialValue: goal?.deadline ?? .now)
        _hasDeadline = State(initialValue: goal?.deadline != nil)
        _selectedLifeArea = State(initialValue: goal?.lifeArea)
    }

    var body: some View {
        Form {
            Section("Цель") {
                TextField("Название цели", text: $title)
                Picker("Промежуток", selection: $scope) {
                    ForEach(GoalScope.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Фокус", isOn: $isFocus)
            }
            Section("Статус") {
                Picker("Статус", selection: $status) {
                    ForEach(GoalStatus.allCases) { Text($0.title).tag($0) }
                }
                Picker("Сложность", selection: $complexity) {
                    Text("Не указана").tag(TaskComplexity?.none)
                    ForEach(TaskComplexity.allCases) { Text($0.title).tag(TaskComplexity?.some($0)) }
                }
                Toggle("Есть дедлайн", isOn: $hasDeadline)
                if hasDeadline {
                    DatePicker("Дедлайн", selection: $deadline, displayedComponents: .date)
                }
            }
            Section("Сфера жизни") {
                Picker("Сфера жизни", selection: $selectedLifeArea) {
                    Text("Нет").tag(LifeArea?.none)
                    ForEach(lifeAreas) { area in
                        Text(area.name).tag(LifeArea?.some(area))
                    }
                }
            }
        }
        .navigationTitle(existingGoal == nil ? "Новая цель" : "Цель")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let goal = existingGoal ?? Goal(title: title)
        goal.title = title
        goal.status = status
        goal.scope = scope
        goal.isFocus = isFocus
        goal.complexity = complexity
        goal.deadline = hasDeadline ? deadline : nil
        goal.lifeArea = selectedLifeArea

        if existingGoal == nil {
            modelContext.insert(goal)
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    GoalsListView()
        .modelContainer(PreviewData.container)
}
