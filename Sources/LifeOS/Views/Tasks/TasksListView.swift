import SwiftUI
import SwiftData

/// "Задачи" (ТЗ §3.1, §6) — list with status/date filters and swipe actions.
/// Representations (views) from the source: Сегодня, По статусу,
/// Просроченные, Архив. Calendar and Back Log views are later increments.
struct TasksListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.date) private var allTasks: [TaskItem]

    @State private var filter: TaskFilter = .today
    @State private var isPresentingNewTask = false

    enum TaskFilter: String, CaseIterable, Identifiable {
        case today = "Сегодня"
        case overdue = "Просроченные"
        case all = "Все"
        case archive = "Архив"

        var id: String { rawValue }
    }

    private var filteredTasks: [TaskItem] {
        switch filter {
        case .today:
            return allTasks.filter { $0.isToday && $0.status.group != .complete }
        case .overdue:
            return allTasks.filter { $0.deadlineBadge == .overdue }
        case .all:
            return allTasks.filter { $0.status.group != .complete }
        case .archive:
            return allTasks.filter { $0.status.group == .complete }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Фильтр", selection: $filter) {
                    ForEach(TaskFilter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowSeparator(.hidden)

                ForEach(filteredTasks) { task in
                    NavigationLink(value: task) {
                        TaskRow(task: task)
                    }
                }
                .onDelete(perform: deleteTasks)
            }
            .listStyle(.plain)
            .navigationTitle("Задачи")
            .navigationDestination(for: TaskItem.self) { task in
                TaskEditView(task: task)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { isPresentingNewTask = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewTask) {
                TaskEditView(task: nil)
            }
        }
    }

    private func deleteTasks(at offsets: IndexSet) {
        for index in offsets {
            let task = filteredTasks[index]
            NotificationManager.shared.scheduleTaskReminder(taskID: task.id, title: task.title, date: nil)
            modelContext.delete(task)
        }
        try? modelContext.save()
    }
}

private struct TaskRow: View {
    @Bindable var task: TaskItem

    var body: some View {
        HStack {
            Button {
                task.status = task.status.group == .complete ? .notStarted : .complete
            } label: {
                Image(systemName: task.status.group == .complete ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.status.group == .complete ? .green : .secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .strikethrough(task.status.group == .complete)
                if !task.tags.isEmpty {
                    Text(task.tags.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if task.deadlineBadge != .none {
                Text(task.deadlineBadge.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(task.deadlineBadge.color)
            }
        }
    }
}

#Preview {
    TasksListView()
        .modelContainer(PreviewData.container)
}
