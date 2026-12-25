import SwiftUI
import SwiftData

/// Карточка задачи: название, заметки, статус, дата, теги, оценка времени,
/// сложность, связи (цель, идея, поездка) и подзадачи.
struct TaskEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var goals: [Goal]
    @Query private var ideas: [Idea]
    @Query private var trips: [Trip]
    @Query(sort: \Client.name) private var clients: [Client]
    @Query(sort: \TaskItem.title) private var allTasks: [TaskItem]

    private let existingTask: TaskItem?

    @State private var title: String
    @State private var notes: String
    @State private var status: TaskStatus
    @State private var date: Date
    @State private var hasDate: Bool
    @State private var complexity: TaskComplexity?
    @State private var tags: Set<String>
    @State private var minutes: Int
    @State private var selectedGoal: Goal?
    @State private var selectedIdea: Idea?
    @State private var selectedTrip: Trip?
    @State private var selectedClient: Client?
    @State private var stage: String
    @State private var newSubtask = ""
    @State private var blockedBy: Set<UUID>
    @State private var repeatRule: TaskRepeat?
    @State private var priority: Int
    @State private var hasTime: Bool
    @State private var reminderMinutes: Int
    @State private var isPinned: Bool

    init(task: TaskItem?, defaultDate: Date? = nil) {
        self.existingTask = task
        _title = State(initialValue: task?.title ?? "")
        _notes = State(initialValue: task?.notes ?? "")
        _status = State(initialValue: task?.status ?? .notStarted)
        _date = State(initialValue: task?.date ?? defaultDate ?? .now)
        _hasDate = State(initialValue: task?.date != nil || (task == nil && defaultDate != nil))
        _complexity = State(initialValue: task?.complexity)
        _tags = State(initialValue: Set(task?.tags ?? []))
        _minutes = State(initialValue: task?.timeEstimateMinutes ?? 0)
        _selectedGoal = State(initialValue: task?.goal)
        _selectedIdea = State(initialValue: task?.idea)
        _selectedClient = State(initialValue: task?.client)
        _stage = State(initialValue: task?.stage ?? "")
        _selectedTrip = State(initialValue: task?.trip)
        _blockedBy = State(initialValue: Set(task?.blockedByIDs ?? []))
        _repeatRule = State(initialValue: task?.repeatRule)
        _priority = State(initialValue: task?.priority ?? 0)
        _hasTime = State(initialValue: task?.hasTime ?? false)
        _reminderMinutes = State(initialValue: task?.reminderMinutes ?? -1)
        _isPinned = State(initialValue: task?.isPinned ?? false)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .tasks, icon: "checklist", caption: "Задача", title: title.isEmpty ? "Новая задача" : title)
                titleCard
                statusCard
                priorityCard
                dateCard
                tagsCard
                detailsCard
                linksCard
                blockersCard
                subtasksCard
                if let existingTask {
                    Button(role: .destructive) {
                        NotificationManager.shared.scheduleTaskReminder(taskID: existingTask.id, title: existingTask.title, date: nil)
                        modelContext.delete(existingTask)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        Label("Удалить задачу", systemImage: "trash")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(DS.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(existingTask == nil ? "Новая задача" : "Задача")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if existingTask == nil {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    // MARK: Карточки

    private var titleCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            TextField("Что нужно сделать?", text: $title, axis: .vertical)
                .font(DS.title(24))
            Divider().overlay(DS.line)
            TextField("Заметки", text: $notes, axis: .vertical)
                .font(.subheadline)
                .foregroundStyle(DS.inkSoft)
                .lineLimit(2...6)
        }
        .card().appear(1)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Статус")
            HStack(spacing: 6) {
                ForEach(TaskStatus.allCases) { s in
                    Button {
                        withAnimation(DS.Motion.tap) { status = s }
                    } label: {
                        Text(s.title)
                            .font(.system(.footnote, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(status == s ? DS.bg : DS.ink)
                            .background(status == s ? s.group.tint : DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .sensoryFeedback(.selection, trigger: status)
        }
        .card().appear(2)
    }

    private var dateCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Toggle(isOn: $hasDate.animation(DS.Motion.tap)) {
                label("Дата и напоминание")
            }
            .tint(DS.accent)
            if hasDate {
                HStack(spacing: 6) {
                    quickDate("Сегодня", 0)
                    quickDate("Завтра", 1)
                    quickDate("+7 дней", 7)
                }
                DatePicker("Дата", selection: $date, displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .tint(DS.accent)
                Divider().overlay(DS.line)
                Toggle(isOn: $hasTime.animation(DS.Motion.tap)) { label("Время") }
                    .tint(DS.accent)
                if hasTime {
                    DatePicker("Время", selection: $date, displayedComponents: [.hourAndMinute])
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(DS.accent)
                }
                HStack {
                    label("Напомнить")
                    Spacer()
                    Picker("Напомнить", selection: $reminderMinutes) {
                        ForEach(ReminderChoice.options, id: \.minutes) { Text($0.title).tag($0.minutes) }
                    }
                    .labelsHidden().tint(DS.inkSoft)
                }
                Divider().overlay(DS.line)
                HStack {
                    label("Повтор")
                    Spacer()
                    Picker("Повтор", selection: $repeatRule) {
                        Text("Нет").tag(TaskRepeat?.none)
                        ForEach(TaskRepeat.allCases) { Text($0.title).tag(TaskRepeat?.some($0)) }
                    }
                    .labelsHidden().tint(DS.inkSoft)
                }
            }
        }
        .card().appear(3)
    }

    private var priorityCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Приоритет")
            HStack(spacing: 6) {
                ForEach(TaskPriority.allCases) { p in
                    Button {
                        withAnimation(DS.Motion.tap) { priority = p.rawValue }
                    } label: {
                        HStack(spacing: 4) {
                            if p != .none { Image(systemName: "flag.fill").font(.caption) }
                            Text(p.title).font(.system(.footnote, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .foregroundStyle(priority == p.rawValue ? DS.bg : DS.ink)
                        .background(priority == p.rawValue ? DS.accent : DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .sensoryFeedback(.selection, trigger: priority)
            Toggle(isOn: $isPinned) { label("Закрепить вверху") }
                .tint(DS.accent)
        }
        .card().appear(2)
    }

    private func quickDate(_ title: String, _ days: Int) -> some View {
        Button {
            date = Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now
        } label: {
            Text(title)
                .font(.system(.footnote, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .foregroundStyle(DS.ink)
                .background(DS.surfaceHigh, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }

    private var tagsCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Теги")
            FlowLayout(spacing: 8) {
                ForEach(TaskTag.all, id: \.name) { item in
                    Button {
                        withAnimation(DS.Motion.tap) {
                            if tags.contains(item.name) { tags.remove(item.name) } else { tags.insert(item.name) }
                        }
                    } label: {
                        Chip(text: item.name.capitalized, color: item.color, filled: tags.contains(item.name))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .card().appear(4)
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            label("Сложность")
            HStack(spacing: 6) {
                ForEach(TaskComplexity.allCases) { c in
                    Button {
                        withAnimation(DS.Motion.tap) { complexity = complexity == c ? nil : c }
                    } label: {
                        Text(c.title)
                            .font(.system(.footnote, weight: .semibold))
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                            .foregroundStyle(complexity == c ? DS.bg : DS.ink)
                            .background(complexity == c ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            Divider().overlay(DS.line)
            label("Этап")
            ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TaskItem.stages, id: \.self) { s in
                    Button {
                        withAnimation(DS.Motion.tap) { stage = stage == s ? "" : s }
                    } label: {
                        Text(s)
                            .font(.system(.caption, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .foregroundStyle(stage == s ? DS.bg : DS.ink)
                            .background(stage == s ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            }
            Divider().overlay(DS.line)
            HStack {
                label("Оценка времени")
                Spacer()
                Stepper(value: $minutes, in: 0...600, step: 15) {
                    Text(minutes == 0 ? "—" : "\(minutes) мин")
                        .font(DS.number(16))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .fixedSize()
            }
        }
        .card().appear(5)
    }

    private var linksCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            label("Связи")
            linkPicker("Цель", systemImage: "target", selection: $selectedGoal, items: goals, name: \.title)
            Divider().overlay(DS.line)
            linkPicker("Идея / проект", systemImage: "lightbulb", selection: $selectedIdea, items: ideas, name: \.title)
            Divider().overlay(DS.line)
            linkPicker("Поездка", systemImage: "airplane", selection: $selectedTrip, items: trips, name: \.title)
            Divider().overlay(DS.line)
            linkPicker("Клиент", systemImage: "person", selection: $selectedClient, items: clients, name: \.name)
        }
        .card().appear(6)
    }

    private func linkPicker<T: Hashable>(_ title: String, systemImage: String, selection: Binding<T?>, items: [T], name: KeyPath<T, String>) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .font(.subheadline).foregroundStyle(DS.ink)
            Spacer()
            Picker(title, selection: selection) {
                Text("Нет").tag(T?.none)
                ForEach(items, id: \.self) { Text($0[keyPath: name]).tag(T?.some($0)) }
            }
            .labelsHidden()
            .tint(DS.inkSoft)
        }
    }

    private var blockersCard: some View {
        let candidates = allTasks.filter { $0.id != existingTask?.id && $0.parentTask == nil && $0.status.group != .complete }
        let blocking = allTasks.filter { other in existingTask.map { other.blockedByIDs.contains($0.id) } ?? false }
        return VStack(alignment: .leading, spacing: DS.s8) {
            label("Блокировки")
            if candidates.isEmpty {
                Text("Нет других открытых задач.").font(.footnote).foregroundStyle(DS.inkSoft)
            } else {
                Text("Сначала нужно выполнить:").font(.footnote).foregroundStyle(DS.inkSoft)
                FlowLayout(spacing: 6) {
                    ForEach(candidates.prefix(30)) { other in
                        Button {
                            withAnimation(DS.Motion.tap) {
                                if blockedBy.contains(other.id) { blockedBy.remove(other.id) } else { blockedBy.insert(other.id) }
                            }
                        } label: {
                            Chip(text: other.title, color: DS.red, filled: blockedBy.contains(other.id))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            if !blocking.isEmpty {
                Divider().overlay(DS.line)
                Text("Эта задача блокирует:").font(.footnote).foregroundStyle(DS.inkSoft)
                ForEach(blocking) { Text("• \($0.title)").font(.subheadline) }
            }
        }
        .card().appear(7)
    }

    private var subtasksCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Подзадачи")
            if let existingTask {
                ForEach(existingTask.subtasks.sorted { $0.createdAt < $1.createdAt }) { sub in
                    SubtaskRow(subtask: sub)
                }
                HStack {
                    Image(systemName: "plus").foregroundStyle(DS.inkSoft)
                    TextField("Добавить подзадачу", text: $newSubtask)
                        .submitLabel(.done)
                        .onSubmit { addSubtask(to: existingTask) }
                }
                .padding(.top, 4)
            } else {
                Text("Подзадачи можно добавить после сохранения.")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            }
        }
        .card().appear(8)
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(.caption, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(DS.inkSoft)
    }

    // MARK: Действия

    private func save() {
        let task = existingTask ?? TaskItem(title: title)
        task.title = title.trimmingCharacters(in: .whitespaces)
        task.notes = notes
        task.status = status
        task.date = hasDate ? date : nil
        task.complexity = complexity
        task.tags = TaskTag.all.map(\.name).filter { tags.contains($0) }
        task.timeEstimateMinutes = minutes == 0 ? nil : minutes
        task.goal = selectedGoal
        task.idea = selectedIdea
        task.trip = selectedTrip
        task.client = selectedClient
        task.stage = stage
        task.blockedByIDs = Array(blockedBy)
        task.repeatRule = hasDate ? repeatRule : nil
        task.priority = priority
        task.hasTime = hasDate && hasTime
        task.reminderMinutes = reminderMinutes
        task.isPinned = isPinned

        if existingTask == nil { modelContext.insert(task) }
        try? modelContext.save()
        NotificationManager.shared.scheduleTask(task)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Задача добавлена", icon: "checkmark")
        dismiss()
    }

    private func addSubtask(to parent: TaskItem) {
        let text = newSubtask.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        let sub = TaskItem(title: text, date: parent.date, parentTask: parent)
        modelContext.insert(sub)
        try? modelContext.save()
        newSubtask = ""
    }
}

private struct SubtaskRow: View {
    @Bindable var subtask: TaskItem
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        HStack(spacing: DS.s12) {
            Button {
                withAnimation(DS.Motion.tap) {
                    subtask.status = subtask.status.group == .complete ? .notStarted : .complete
                }
                try? modelContext.save()
            } label: {
                Image(systemName: subtask.status.group == .complete ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(subtask.status.group == .complete ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressStyle())
            TextField("Подзадача", text: $subtask.title)
                .strikethrough(subtask.status.group == .complete)
            Button {
                modelContext.delete(subtask)
                try? modelContext.save()
            } label: {
                Image(systemName: "xmark").font(.caption).foregroundStyle(DS.inkSoft)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    NavigationStack { TaskEditView(task: nil) }
        .modelContainer(PreviewData.container)
}
