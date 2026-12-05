import SwiftUI
import SwiftData

/// Add/edit form for a single task, including the "Подзадача" quick-add
/// button (ТЗ §3.1, §5.3) and goal linking.
struct TaskEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var goals: [Goal]
    @Query private var ideas: [Idea]

    /// `nil` means "create a new task"; non-nil means "edit this task".
    private let existingTask: TaskItem?

    @State private var title: String
    @State private var notes: String
    @State private var status: TaskStatus
    @State private var date: Date
    @State private var hasDate: Bool
    @State private var complexity: TaskComplexity?
    @State private var selectedGoal: Goal?
    @State private var selectedIdea: Idea?

    init(task: TaskItem?) {
        self.existingTask = task
        _title = State(initialValue: task?.title ?? "")
        _notes = State(initialValue: task?.notes ?? "")
        _status = State(initialValue: task?.status ?? .notStarted)
        _date = State(initialValue: task?.date ?? .now)
        _hasDate = State(initialValue: task?.date != nil)
        _complexity = State(initialValue: task?.complexity)
        _selectedGoal = State(initialValue: task?.goal)
        _selectedIdea = State(initialValue: task?.idea)
    }

    var body: some View {
        Form {
            Section("Название") {
                TextField("Что нужно сделать?", text: $title)
                TextField("Заметки", text: $notes, axis: .vertical)
            }

            Section("Статус и срок") {
                Picker("Статус", selection: $status) {
                    ForEach(TaskStatus.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Есть дата", isOn: $hasDate)
                if hasDate {
                    DatePicker("Дата", selection: $date, displayedComponents: [.date, .hourAndMinute])
                }
                Picker("Сложность", selection: $complexity) {
                    Text("Не указана").tag(TaskComplexity?.none)
                    ForEach(TaskComplexity.allCases) { Text($0.title).tag(TaskComplexity?.some($0)) }
                }
            }

            Section("Связи") {
                Picker("Связанная цель", selection: $selectedGoal) {
                    Text("Нет").tag(Goal?.none)
                    ForEach(goals) { goal in
                        Text(goal.title).tag(Goal?.some(goal))
                    }
                }
                Picker("Идея / проект", selection: $selectedIdea) {
                    Text("Нет").tag(Idea?.none)
                    ForEach(ideas) { idea in
                        Text(idea.title).tag(Idea?.some(idea))
                    }
                }
            }

            if let existingTask {
                Section("Подзадачи") {
                    ForEach(existingTask.subtasks) { subtask in
                        Text(subtask.title)
                    }
                    Button("Добавить подзадачу", action: { addSubtask(to: existingTask) })
                }
            }
        }
        .navigationTitle(existingTask == nil ? "Новая задача" : "Задача")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let task = existingTask ?? TaskItem(title: title)
        task.title = title
        task.notes = notes
        task.status = status
        task.date = hasDate ? date : nil
        task.complexity = complexity
        task.goal = selectedGoal
        task.idea = selectedIdea

        if existingTask == nil {
            modelContext.insert(task)
        }
        try? modelContext.save()
        NotificationManager.shared.scheduleTaskReminder(taskID: task.id, title: task.title, date: task.date)
        dismiss()
    }

    private func addSubtask(to parent: TaskItem) {
        let subtask = TaskItem(title: "Новая подзадача", parentTask: parent)
        modelContext.insert(subtask)
        try? modelContext.save()
    }
}

#Preview {
    NavigationStack {
        TaskEditView(task: nil)
    }
    .modelContainer(PreviewData.container)
}
