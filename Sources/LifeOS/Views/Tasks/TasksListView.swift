import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// «Задачи»: Сегодня · Неделя · Просроченные · Бэклог · Все · Архив,
/// фильтр по тегу, быстрое добавление, свайпы, подзадачи.
struct TasksListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.date) private var allTasks: [TaskItem]

    @State private var filter: TaskFilter = .today
    @State private var tag: String?
    @State private var listFilter: String?
    @AppStorage(TaskLists.storageKey) private var storedLists = ""
    @State private var isPresentingNewTask = false
    @State private var tick = 0
    @State private var rescheduling: TaskItem?
    @State private var weekOffset = 0
    @State private var mode: ViewMode = .list
    @State private var query = ""
    @State private var sort: SortMode = .date

    enum ViewMode: String, CaseIterable, Identifiable {
        case list = "Список", board = "Борд"
        var id: String { rawValue }
    }

    enum SortMode: String, CaseIterable, Identifiable {
        case date = "По дате", title = "По названию", created = "Сначала новые", complexity = "По сложности"
        var id: String { rawValue }
    }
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

    private var baseFiltered: [TaskItem] {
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
        let byList = listFilter.map { name in base.filter { $0.listName == name } } ?? base
        guard let tag else { return byList }
        return byList.filter { $0.tags.contains(tag) }
    }

    private func matches(_ t: TaskItem) -> Bool {
        (query.isEmpty || t.title.localizedCaseInsensitiveContains(query) || t.notes.localizedCaseInsensitiveContains(query))
            && (tag == nil || t.tags.contains(tag!))
    }

    private var filtered: [TaskItem] {
        let items = baseFiltered.filter(matches)
        switch sort {
        case .date: return items.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture)
        }
        case .title: return items.sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
        case .created: return items.sorted { $0.createdAt > $1.createdAt }
        case .complexity: return items.sorted { ($0.complexity?.sortOrder ?? 9) < ($1.complexity?.sortOrder ?? 9) }
        }
    }

    private var boardTasks: [TaskItem] { roots.filter(matches) }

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
                ScreenHeader(title: "Задачи", subtitle: mode == .board ? "\(boardTasks.count) всего" : "\(filtered.count) в списке")

                if mode == .list { progressHero }

                HStack(spacing: DS.s8) {
                    HStack(spacing: DS.s8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
                        TextField("Поиск по задачам", text: $query)
                        if !query.isEmpty {
                            Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(DS.inkSoft) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, DS.s16).padding(.vertical, 11)
                    .background(DS.surfaceHigh, in: Capsule())

                    Menu {
                        Picker("Сортировка", selection: $sort) {
                            ForEach(SortMode.allCases) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .foregroundStyle(DS.ink)
                            .frame(width: 42, height: 42)
                            .background(DS.surfaceHigh, in: Circle())
                    }
                }

                AuroraSegmented(selection: $mode, items: ViewMode.allCases.map { ($0, $0.rawValue) })

                if mode == .list { filterBar }
                if mode == .list && filter == .week { weekStrip }
                combinedBar

                if mode == .board {
                    TaskBoard(tasks: boardTasks) { tick += 1 }
                } else if filtered.isEmpty {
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

    private var todayTasks: [TaskItem] { roots.filter { $0.isToday } }
    private var todayDone: Int { todayTasks.filter { $0.status.group == .complete }.count }

    private var progressHero: some View {
        let total = todayTasks.count
        let progress = total == 0 ? 0 : Double(todayDone) / Double(total)
        return HStack(spacing: DS.s16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("СЕГОДНЯ")
                    .font(.system(size: 11, weight: .bold)).tracking(1.2)
                    .foregroundStyle(.white.opacity(0.75))
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(todayDone)").font(DS.number(44)).foregroundStyle(.white)
                    Text("из \(total)")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Text(total == 0 ? "Свободный день" : (todayDone == total ? "Всё сделано" : "Осталось \(total - todayDone)"))
                    .font(.footnote).foregroundStyle(.white.opacity(0.8))
            }
            Spacer()
            ProgressRing(value: progress, lineWidth: 9, color: .white)
                .frame(width: 64, height: 64)
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.tasks, tl: 30, tr: 14, br: 30, bl: 14)
        .accessibilityElement(children: .combine)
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
        return date.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).capitalized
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
                                    .background((filter == f ? DS.onLime : DS.ink).opacity(0.18), in: Capsule())
                            }
                        }
                        .font(.system(.subheadline, weight: .semibold))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .foregroundStyle(filter == f ? DS.onLime : DS.ink)
                        .background(filter == f ? AnyShapeStyle(DS.lime) : AnyShapeStyle(.ultraThinMaterial), in: Capsule())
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
                Text(weekDays.first.map { $0.formatted(.dateTime.locale(DS.ru).day().month(.wide)) } ?? "")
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
                            Text(day.formatted(.dateTime.locale(DS.ru).weekday(.abbreviated)).uppercased())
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

    /// Списки и теги в одной строке: меньше шума под вкладками.
    private var combinedBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TaskLists.all(storedLists), id: \.self) { name in
                    let on = listFilter == name
                    Button {
                        withAnimation(DS.Motion.tap) { listFilter = on ? nil : name }
                    } label: {
                        Label(name, systemImage: "tray")
                            .font(.system(.footnote, weight: .semibold))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(on ? DS.bg : DS.ink)
                            .background(on ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
                Rectangle().fill(DS.line).frame(width: 1, height: 18).padding(.horizontal, 4)
                ForEach(TaskTag.all, id: \.name) { item in
                    let on = tag == item.name
                    Button {
                        withAnimation(DS.Motion.tap) { tag = on ? nil : item.name }
                    } label: {
                        Text("#\(item.name.lowercased())")
                            .font(.system(.footnote, weight: .semibold))
                            .padding(.horizontal, 10).padding(.vertical, 8)
                            .foregroundStyle(on ? DS.bg : item.color)
                            .background(on ? item.color : item.color.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollClipDisabled()
    }

    private var listBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(TaskLists.all(storedLists), id: \.self) { name in
                    let on = listFilter == name
                    Button {
                        withAnimation(DS.Motion.tap) { listFilter = on ? nil : name }
                    } label: {
                        Label(name, systemImage: "tray")
                            .font(.system(.footnote, weight: .semibold))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(on ? DS.bg : DS.ink)
                            .background(on ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollClipDisabled()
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
                            Button("Перенести…", systemImage: "calendar") { rescheduling = task }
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
        .sheet(item: $rescheduling) { t in
            RescheduleSheet(task: t) { save(); tick += 1 }
        }
    }

    private func save() { try? modelContext.save() }

    private func delete(_ task: TaskItem) {
        withAnimation(DS.Motion.move) { TaskTrash.trash(task, in: modelContext) }
        FlightCenter.shared.fire("В корзине", icon: "trash")
    }
}

#Preview {
    NavigationStack { TasksListView() }
        .modelContainer(PreviewData.container)
}


/// Канбан: колонки по статусам, перетаскивание карточек между колонками.
private struct TaskBoard: View {
    let tasks: [TaskItem]
    var onMove: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Query private var everyTask: [TaskItem]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: DS.s12) {
                ForEach(TaskStatus.allCases) { status in
                    column(status)
                }
            }
            .padding(.vertical, 4)
        }
        .scrollClipDisabled()
    }

    private func column(_ status: TaskStatus) -> some View {
        let items = tasks.filter { $0.status == status }
        return VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: 8) {
                Circle().fill(status.group.tint).frame(width: 9, height: 9)
                Text(status.title).font(.system(.subheadline, weight: .semibold))
                Text("\(items.count)").font(.footnote).foregroundStyle(DS.inkSoft)
                Spacer()
            }
            ForEach(items) { task in
                NavigationLink(value: task) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(task.title).font(.system(.subheadline, weight: .medium)).foregroundStyle(DS.ink)
                            .multilineTextAlignment(.leading)
                        HStack(spacing: 4) {
                            ForEach(task.tags.prefix(2), id: \.self) { Chip(text: $0.capitalized, color: TaskTag.color($0)) }
                        }
                        if let date = task.date {
                            Label(date.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)), systemImage: "calendar")
                                .font(.caption).foregroundStyle(task.deadlineBadge == .overdue ? DS.red : DS.inkSoft)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
                }
                .buttonStyle(PressStyle())
                .draggable(task.id.uuidString)
            }
            if items.isEmpty {
                Text("Перетащи сюда").font(.footnote).foregroundStyle(DS.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
        }
        .padding(10)
        .frame(width: 240)
        .background(DS.surfaceHigh.opacity(0.55), in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first.flatMap(UUID.init(uuidString:)),
                  let task = everyTask.first(where: { $0.id == id }) else { return false }
            withAnimation(DS.Motion.move) { task.status = status }
            try? modelContext.save()
            onMove()
            return true
        }
    }
}
