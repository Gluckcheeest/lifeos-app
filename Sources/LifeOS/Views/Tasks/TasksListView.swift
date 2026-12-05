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
    @State private var weekOffset = 0
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)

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
            base = roots.filter { $0.date.map { Calendar.current.isDate($0, inSameDayAs: selectedDay) } ?? false }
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
                if filter == .week { weekStrip }
                tagBar

                if filtered.isEmpty {
                    EmptyHint(systemImage: filter == .archive ? "archivebox" : "checkmark.seal", text: emptyText)
                        .card()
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
            NavigationStack { TaskEditView(task: nil, defaultDate: filter == .today ? .now : (filter == .week ? selectedDay : nil)) }
                .presentationDetents([.large])
        }
        .sensoryFeedback(.success, trigger: tick)
    }

    private var emptyText: String {
        switch filter {
        case .today: return "На сегодня всё сделано или ничего не запланировано."
        case .week: return "На этот день задач нет."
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

    private var weekDays: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let monday = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let start = cal.date(byAdding: .weekOfYear, value: weekOffset, to: monday) ?? monday
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private var weekStrip: some View {
        VStack(spacing: DS.s8) {
            HStack {
                Text(weekDays.first.map { $0.formatted(.dateTime.day().month(.wide)) } ?? "")
                    .font(DS.title(18))
                Spacer()
                Button { withAnimation(DS.Motion.move) { weekOffset -= 1 } } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(PressStyle()).frame(width: 36, height: 36)
                Button { withAnimation(DS.Motion.move) { weekOffset = 0; selectedDay = Calendar.current.startOfDay(for: .now) } } label: { Text("Сегодня").font(.footnote.weight(.semibold)) }
                    .buttonStyle(PressStyle())
                Button { withAnimation(DS.Motion.move) { weekOffset += 1 } } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(PressStyle()).frame(width: 36, height: 36)
            }
            .foregroundStyle(DS.ink)

            HStack(spacing: 6) {
                ForEach(weekDays, id: \.self) { day in
                    let isSel = Calendar.current.isDate(day, inSameDayAs: selectedDay)
                    let n = roots.filter { $0.status.group != .complete && ($0.date.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false) }.count
                    Button {
                        withAnimation(DS.Motion.tap) { selectedDay = day }
                    } label: {
                        VStack(spacing: 4) {
                            Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(isSel ? DS.bg.opacity(0.8) : DS.inkSoft)
                            Text("\(Calendar.current.component(.day, from: day))")
                                .font(DS.number(18))
                            Circle()
                                .fill(n > 0 ? (isSel ? DS.bg : DS.accent) : .clear)
                                .frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .foregroundStyle(isSel ? DS.bg : DS.ink)
                        .background(isSel ? DS.ink : (Calendar.current.isDateInToday(day) ? DS.accent.opacity(0.16) : DS.surface),
                                    in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .sensoryFeedback(.selection, trigger: selectedDay)
        }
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
