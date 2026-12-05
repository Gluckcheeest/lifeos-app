import SwiftUI
import SwiftData

/// «Задачи»: Сегодня · Неделя · Просроченные · Бэклог · Все · Архив,
/// фильтр по тегу, быстрое добавление, свайпы, подзадачи.
struct TasksListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.date) private var allTasks: [TaskItem]

    @State private var filter: TaskFilter = .today
    @State private var tag: String?
    @State private var isPresentingNewTask = false
    @State private var tick = 0

    enum TaskFilter: String, CaseIterable, Identifiable {
        case today = "Сегодня"
        case week = "Неделя"
        case overdue = "Просрочено"
        case backlog = "Бэклог"
        case all = "Все"
        case archive = "Архив"
        var id: String { rawValue }
    }

    /// Корневые задачи (подзадачи показываются внутри родителя).
    private var roots: [TaskItem] { allTasks.filter { $0.parentTask == nil } }

    private var filtered: [TaskItem] {
        let base: [TaskItem]
        switch filter {
        case .today: base = roots.filter { $0.isToday && $0.status.group != .complete }
        case .week:
            let start = Calendar.current.startOfDay(for: .now)
            let end = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
            base = roots.filter { ($0.date ?? .distantPast) >= start && ($0.date ?? .distantFuture) < end && $0.status.group != .complete }
        case .overdue: base = roots.filter { $0.deadlineBadge == .overdue }
        case .backlog: base = roots.filter { $0.date == nil && $0.status.group != .complete }
        case .all: base = roots.filter { $0.status.group != .complete }
        case .archive: base = roots.filter { $0.status.group == .complete }
        }
        guard let tag else { return base }
        return base.filter { $0.tags.contains(tag) }
    }

    private func count(_ f: TaskFilter) -> Int {
        switch f {
        case .today: return roots.filter { $0.isToday && $0.status.group != .complete }.count
        case .overdue: return roots.filter { $0.deadlineBadge == .overdue }.count
        case .backlog: return roots.filter { $0.date == nil && $0.status.group != .complete }.count
        default: return 0
        }
    }

    /// Для вида «Неделя» — группировка по дням.
    private var weekGroups: [(day: Date, tasks: [TaskItem])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.date ?? .now) }
        return grouped.keys.sorted().map { ($0, grouped[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Задачи", subtitle: "\(filtered.count) в списке") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewTask = true }
                }

                filterBar
                tagBar

                if filtered.isEmpty {
                    EmptyHint(systemImage: filter == .archive ? "archivebox" : "checkmark.seal", text: emptyText)
                        .card()
                } else if filter == .week {
                    ForEach(weekGroups, id: \.day) { group in
                        VStack(alignment: .leading, spacing: DS.s8) {
                            Text(dayTitle(group.day))
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(Calendar.current.isDateInToday(group.day) ? DS.accent : DS.inkSoft)
                                .padding(.horizontal, 4)
                            taskList(group.tasks)
                        }
                    }
                } else {
                    taskList(filtered)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: TaskItem.self) { TaskEditView(task: $0) }
        .sheet(isPresented: $isPresentingNewTask) {
            NavigationStack { TaskEditView(task: nil, defaultDate: filter == .today ? .now : nil) }
                .presentationDetents([.large])
        }
        .sensoryFeedback(.success, trigger: tick)
    }

    private var emptyText: String {
        switch filter {
        case .today: return "На сегодня всё сделано или ничего не запланировано."
        case .week: return "На ближайшую неделю задач нет."
        case .overdue: return "Просроченных нет — отлично."
        case .backlog: return "Бэклог пуст: у всех задач есть дата."
        case .all: return "Задач пока нет. Нажми «+»."
        case .archive: return "В архиве пока ничего нет."
        }
    }

    private func dayTitle(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Сегодня" }
        if Calendar.current.isDateInTomorrow(date) { return "Завтра" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.s8) {
                ForEach(TaskFilter.allCases) { f in
                    Button {
                        withAnimation(DS.Motion.tap) { filter = f }
                    } label: {
                        HStack(spacing: 6) {
                            Text(f.rawValue)
                            let n = count(f)
                            if n > 0 {
                                Text("\(n)")
                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background((filter == f ? DS.bg : DS.ink).opacity(0.15), in: Capsule())
                            }
                        }
                        .font(.system(.subheadline, weight: .semibold))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .foregroundStyle(filter == f ? DS.bg : DS.ink)
                        .background(filter == f ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: filter)
    }

    private var tagBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TaskTag.all, id: \.name) { item in
                    Button {
                        withAnimation(DS.Motion.tap) { tag = tag == item.name ? nil : item.name }
                    } label: {
                        Chip(text: item.name.capitalized, color: item.color, filled: tag == item.name)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollClipDisabled()
    }

    private func taskList(_ tasks: [TaskItem]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(tasks) { task in
                VStack(spacing: 0) {
                    TaskLine(task: task) { tick += 1 }
                        .contextMenu {
                            Button("Сегодня", systemImage: "sun.max") { task.date = .now; save() }
                            Button("Завтра", systemImage: "sunrise") {
                                task.date = Calendar.current.date(byAdding: .day, value: 1, to: .now); save()
                            }
                            Button("В бэклог", systemImage: "tray") { task.date = nil; save() }
                            Button("Удалить", systemImage: "trash", role: .destructive) { delete(task) }
                        }
                    Divider().overlay(DS.line)
                }
            }
        }
        .padding(.horizontal, DS.s16)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
    }

    private func save() { try? modelContext.save() }

    private func delete(_ task: TaskItem) {
        NotificationManager.shared.scheduleTaskReminder(taskID: task.id, title: task.title, date: nil)
        withAnimation(DS.Motion.move) { modelContext.delete(task) }
        save()
    }
}

#Preview {
    NavigationStack { TasksListView() }
        .modelContainer(PreviewData.container)
}
