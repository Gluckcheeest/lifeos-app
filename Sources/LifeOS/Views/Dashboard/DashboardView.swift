import SwiftUI
import SwiftData

/// «Сегодня» — главный экран: ассистент, прогресс дня, просроченные,
/// задачи на сегодня, цели в фокусе, идеи в работе, быстрые переходы.
struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var assistants: [PersonalAssistant]
    @Query(sort: \TaskItem.date) private var allTasks: [TaskItem]
    @Query private var goals: [Goal]
    @Query private var ideas: [Idea]
    @Query private var days: [HabitDay]

    @State private var tick = 0
    @State private var quickTitle = ""
    @AppStorage("habitShowToday") private var habitShowToday = true
    @AppStorage("dayFormat") private var dayFormat = "list"
    @Query(filter: #Predicate<CustomHabit> { !$0.isArchived }) private var customHabits: [CustomHabit]
    @FocusState private var quickFocused: Bool

    private var assistant: PersonalAssistant { assistants.first ?? PersonalAssistant() }
    private var todayTasks: [TaskItem] {
        allTasks.filter { $0.isToday && $0.status.group != .complete }.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            if $0.priority != $1.priority { return $0.priority > $1.priority }
            return ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture)
        }
    }
    private var doneToday: [TaskItem] { allTasks.filter { $0.isToday && $0.status.group == .complete } }
    private var overdueTasks: [TaskItem] { allTasks.filter { $0.deadlineBadge == .overdue } }
    private var focusGoals: [Goal] { goals.filter { $0.isFocus && $0.status.group != .complete } }
    private var activeIdeas: [Idea] { ideas.filter { $0.status.group == .inProgress } }
    private var habitToday: HabitDay? { days.first(where: \.isToday) }

    @AppStorage("homeBlocks") private var homeBlocksRaw = ""

    @ViewBuilder
    private func homeBlockView(_ block: HomeBlock) -> some View {
        switch block {
        case .overdue: if !overdueTasks.isEmpty { overdueCard }
        case .today: todaySection
        case .habits: habitsCard
        case .mood: moodCard
        case .pets: PetTodayCard()
        case .life: LifeCards()
        case .goals: if !focusGoals.isEmpty { goalsSection }
        case .ideas: if !activeIdeas.isEmpty { ideasSection }
        case .shortcuts: shortcutsSection
        case .memories: MemoriesCard()
        case .streaks: StreaksCard()
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s24) {
                header
                summaryCard.appear(0)
                ForEach(HomeBlock.layout(from: homeBlocksRaw).filter(\.visible), id: \.block.id) { item in
                    homeBlockView(item.block)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: TaskItem.self) { TaskEditView(task: $0) }
        .navigationDestination(for: Goal.self) { GoalEditView(goal: $0) }
        .navigationDestination(for: Idea.self) { IdeaEditView(idea: $0) }
        .sensoryFeedback(.success, trigger: tick)
        .onAppear { ensureAssistantExists(); CarryOver.run(in: modelContext) }
    }

    // MARK: Шапка

    private var header: some View {
        HStack(alignment: .center, spacing: DS.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).uppercased())
                    .font(.system(.caption, weight: .semibold)).tracking(0.8)
                    .foregroundStyle(DS.inkSoft)
                Text(greeting)
                    .font(DS.title(30)).tracking(-0.6)
                    .foregroundStyle(DS.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            NavigationLink { GlobalSearchView().warmScreen() } label: { headerIcon("magnifyingglass") }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Поиск")
            NavigationLink { SettingsView().warmScreen() } label: { headerIcon("gearshape") }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Настройки")
        }
        .padding(.top, DS.s8)
    }

    private func headerIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(DS.ink)
            .frame(width: 44, height: 44)
            .controlGlass(Circle())
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        let part: String
        switch hour {
        case 5..<12: part = "Доброе утро"
        case 12..<18: part = "Добрый день"
        case 18..<23: part = "Добрый вечер"
        default: part = "Доброй ночи"
        }
        return assistant.name.isEmpty ? part : "\(part), \(assistant.name)"
    }

    // MARK: Итог дня

    private var tasksTotal: Int { doneToday.count + todayTasks.count }
    private var tasksProgress: Double { tasksTotal == 0 ? 0 : Double(doneToday.count) / Double(tasksTotal) }

    private var summaryTitle: String {
        if tasksTotal == 0 { return "На сегодня пока пусто" }
        if todayTasks.isEmpty { return "Всё сделано!" }
        let n = todayTasks.count
        return "\(PetStore.plural(n, "задача осталась", "задачи остались", "задач осталось")) на сегодня"
    }

    private var summarySubtitle: String {
        if tasksTotal == 0 { return "Добавь первую задачу ниже или отметь привычки." }
        if todayTasks.isEmpty { return "Выполнено \(doneToday.count). Можно выдохнуть." }
        return "Выполнено \(doneToday.count) из \(tasksTotal)."
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            HStack(alignment: .top, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(todayTasks.isEmpty ? (tasksTotal == 0 ? "—" : "✓") : "\(todayTasks.count)")
                        .font(DS.number(56)).foregroundStyle(.white)
                        .contentTransition(.numericText())
                    Text(summaryTitle)
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(summarySubtitle)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                ZStack {
                    ProgressRing(value: tasksProgress, lineWidth: 6, color: .white)
                    Text("\(Int(tasksProgress * 100))%")
                        .font(DS.number(15)).foregroundStyle(.white)
                }
                .frame(width: 64, height: 64)
            }
            Rectangle().fill(.white.opacity(0.14)).frame(height: 1)
            HStack(spacing: 0) {
                NavigationLink { HabitsTodayView().warmScreen() } label: {
                    summaryStat(icon: "flame.fill", title: "Привычки", value: "\(Int((habitToday?.progress ?? 0) * 100))%")
                }
                .buttonStyle(PressStyle())
                NavigationLink { HabitsTodayView().warmScreen() } label: {
                    summaryStat(icon: "bolt.fill", title: "Энергия", value: EnergyLevel.emoji(habitToday?.energyLevel))
                }
                .buttonStyle(PressStyle())
                summaryStat(icon: "target", title: "Цели", value: "\(focusGoals.count)")
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.tasks, tl: 30, tr: 30, br: 30, bl: 14)
    }

    private func summaryStat(icon: String, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(.white.opacity(0.7))
            Text(value).font(DS.number(18)).foregroundStyle(.white).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Привычки

    private var habitsCard: some View {
        let value = habitToday?.progress ?? 0
        return NavigationLink { HabitsTodayView().warmScreen() } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(LinearGradient(colors: Gamma.habits.colors, startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                VStack(alignment: .leading, spacing: 6) {
                    Text("Привычки на сегодня")
                        .font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.ink.opacity(0.1))
                            Capsule().fill(DS.lime).frame(width: max(8, proxy.size.width * value))
                        }
                    }
                    .frame(height: 8)
                    Text(value >= 1 ? "Все привычки отмечены" : "Выполнено \(Int(value * 100))%. Нажми, чтобы отметить")
                        .font(.footnote).foregroundStyle(DS.inkSoft)
                    if habitShowToday && !customHabits.isEmpty {
                        Text("Мои: \(customHabits.filter { $0.isDone(on: .now) }.count) из \(customHabits.count)")
                            .font(.footnote.weight(.semibold)).foregroundStyle(DS.inkSoft)
                    }
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(DS.inkSoft)
            }
            .card()
        }
        .buttonStyle(PressStyle())
    }

    // MARK: Разделы под рукой

    private struct Shortcut: Identifiable {
        let id: String
        let title: String
        let icon: String
        let tint: Color
        let destination: AnyView
    }

    private var shortcuts: [Shortcut] {
        [
            Shortcut(id: "calendar", title: "Календарь", icon: "calendar", tint: DS.red, destination: AnyView(MonthCalendarView().warmScreen())),
            Shortcut(id: "focus", title: "Фокус", icon: "timer", tint: DS.accent, destination: AnyView(FocusTimerView().warmScreen())),
            Shortcut(id: "notes", title: "Заметки", icon: "note.text", tint: DS.blue, destination: AnyView(NotesView().warmScreen())),
            Shortcut(id: "shopping", title: "Покупки", icon: "cart", tint: DS.green, destination: AnyView(ShoppingHomeView().warmScreen())),
            Shortcut(id: "pets", title: "Питомцы", icon: "pawprint", tint: DS.accent, destination: AnyView(PetsHomeView().warmScreen())),
            Shortcut(id: "trips", title: "Поездки", icon: "airplane", tint: DS.purple, destination: AnyView(TripsView().warmScreen())),
            Shortcut(id: "library", title: "Библиотека", icon: "books.vertical", tint: DS.blue, destination: AnyView(LibraryView().warmScreen()))
        ]
    }

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            SectionHeader("Быстрый доступ", subtitle: "остальное во вкладке «Ещё»")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.s12) {
                    ForEach(shortcuts) { item in
                        NavigationLink { item.destination } label: {
                            VStack(spacing: 8) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(item.tint)
                                    .frame(width: 60, height: 60)
                                    .background(GlassSurface())
                                Text(item.title)
                                    .font(.system(.caption, weight: .medium))
                                    .foregroundStyle(DS.ink)
                                    .lineLimit(1)
                            }
                            .frame(width: 72)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    // MARK: Чек-ин настроения

    private static let quickMoods = ["РАДОСТЬ", "СПОКОЙСТВИЕ", "ПРОДУКТИВНОСТЬ", "РАССЕЯННОСТЬ", "УСТАЛОСТЬ", "ТРЕВОЖНОСТЬ"]

    private var moodCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Как ты сегодня?").font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
            FlowLayout(spacing: 8) {
                ForEach(Self.quickMoods.compactMap { MoodOption.find($0) }) { mood in
                    let isOn = habitToday?.moods.contains(mood.name) ?? false
                    Button { toggleMood(mood.name) } label: {
                        Text(mood.label)
                            .font(.system(.footnote, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .foregroundStyle(isOn ? DS.onLime : DS.ink)
                            .background(isOn ? AnyShapeStyle(DS.lime) : AnyShapeStyle(Color.white.opacity(0.08)), in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .card()
        .sensoryFeedback(.selection, trigger: habitToday?.moods.count ?? 0)
    }

    private func toggleMood(_ name: String) {
        let day: HabitDay
        if let existing = habitToday {
            day = existing
        } else {
            day = HabitDay(date: .now)
            modelContext.insert(day)
        }
        withAnimation(DS.Motion.tap) {
            if day.moods.contains(name) { day.moods.removeAll { $0 == name } } else { day.moods.append(name) }
        }
        try? modelContext.save()
    }

    // MARK: Просроченные

    private var overdueCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            VStack(alignment: .leading, spacing: DS.s8) {
                Label("Просрочено: \(overdueTasks.count)", systemImage: "exclamationmark.circle.fill")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DS.red)
                PillButton(title: "Перенести на сегодня", systemImage: "arrow.uturn.forward") {
                    withAnimation(DS.Motion.move) {
                        for task in overdueTasks { task.date = .now }
                        try? modelContext.save()
                    }
                    tick += 1
                }
            }
            ForEach(overdueTasks.prefix(4)) { task in
                NavigationLink(value: task) {
                    HStack {
                        Circle().fill(DS.red).frame(width: 6, height: 6)
                        Text(task.title).font(.subheadline).foregroundStyle(DS.ink).lineLimit(1)
                        Spacer()
                        if let date = task.date {
                            Text(date.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)))
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.red.opacity(0.09), in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.red.opacity(0.25), lineWidth: 0.5))
    }

    // MARK: Сегодня

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            SectionHeader("Задачи на сегодня", subtitle: "\(doneToday.count) из \(doneToday.count + todayTasks.count)")

            HStack(spacing: DS.s8) {
                Image(systemName: "plus").foregroundStyle(DS.inkSoft)
                TextField("Задача: завтра 18:30 !3 #личное", text: $quickTitle)
                    .focused($quickFocused)
                    .submitLabel(.done)
                    .onSubmit(addQuick)
                if !quickTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button(action: addQuick) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(DS.onLime)
                            .frame(width: 30, height: 30)
                            .background(DS.lime, in: Circle())
                    }
                    .buttonStyle(PressStyle())
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("Добавить задачу")
                }
            }
            .animation(DS.Motion.tap, value: quickTitle.isEmpty)
            .padding(.horizontal, DS.s16)
            .padding(.vertical, 14)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))

            if todayTasks.isEmpty && doneToday.isEmpty {
                EmptyHint(systemImage: "sun.max", text: "На сегодня пусто. Добавь задачу выше — или выдохни.")
                    .card()
            } else {
                TodayTasksList(open: todayTasks, done: doneToday, format: DayFormat(rawValue: dayFormat) ?? .list) { tick += 1 }
            }
        }
    }

    private func addQuick() {
        let raw = quickTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let parsed = QuickAddParser.parse(raw)
        withAnimation(DS.Motion.move) {
            let task = TaskItem(title: parsed.title, date: parsed.date, tags: parsed.tags)
            task.priority = parsed.priority
            task.hasTime = parsed.hasTime
            modelContext.insert(task)
            try? modelContext.save()
            NotificationManager.shared.scheduleTask(task)
        }
        quickTitle = ""
        tick += 1
    }

    // MARK: Цели и идеи

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            SectionHeader("Цели в фокусе")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.s12) {
                    ForEach(focusGoals) { goal in
                        NavigationLink(value: goal) {
                            VStack(alignment: .leading, spacing: DS.s12) {
                                ProgressRing(value: goal.progress, lineWidth: 6, color: DS.green)
                                    .frame(width: 44, height: 44)
                                    .overlay(Text("\(Int(goal.progress * 100))").font(DS.number(12)))
                                Text(goal.title)
                                    .font(.system(.subheadline, weight: .semibold))
                                    .foregroundStyle(DS.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Text(goal.scope.title).font(.caption).foregroundStyle(DS.inkSoft)
                            }
                            .frame(width: 150, height: 150, alignment: .topLeading)
                            .card()
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    private var ideasSection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            SectionHeader("Идеи и проекты в работе")
            VStack(spacing: DS.s8) {
                ForEach(activeIdeas.prefix(4)) { idea in
                    NavigationLink(value: idea) {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "lightbulb.fill").foregroundStyle(DS.yellow)
                            Text(idea.title).font(.subheadline.weight(.medium)).foregroundStyle(DS.ink).lineLimit(1)
                            Spacer()
                            Text("\(Int(idea.progress * 100))%").font(DS.number(14)).foregroundStyle(DS.inkSoft)
                        }
                        .card(padding: 14)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private func ensureAssistantExists() {
        guard assistants.isEmpty else { return }
        modelContext.insert(PersonalAssistant())
        try? modelContext.save()
    }
}

/// Строка задачи с круглым чекбоксом (общая для «Сегодня» и «Задач»).
struct TaskLine: View {
    @Bindable var task: TaskItem
    var onToggle: () -> Void = {}
    @Environment(\.modelContext) private var modelContext
    @Query private var everyTask: [TaskItem]

    private var priorityTint: Color {
        switch task.priority {
        case 3: return DS.red
        case 2: return DS.ink
        case 1: return DS.inkSoft
        default: return task.status.group.tint
        }
    }

    private var isBlocked: Bool {
        everyTask.contains { task.blockedByIDs.contains($0.id) && $0.status.group != .complete }
    }

    var body: some View {
        HStack(spacing: DS.s12) {
            Button {
                withAnimation(DS.Motion.tap) { task.toggleDone(in: modelContext) }
                onToggle()
            } label: {
                Image(systemName: task.status.group == .complete ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundStyle(task.status.group == .complete ? DS.green : priorityTint)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: task.status.group == .complete)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(task.status.group == .complete ? "Вернуть в работу" : "Выполнить")

            NavigationLink(value: task) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(task.status.group == .complete ? DS.inkSoft : DS.ink)
                        .strikethrough(task.status.group == .complete, color: DS.inkSoft)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    FlowLayout(spacing: 8) {
                        if task.wontDo {
                            Label("Не буду", systemImage: "xmark.circle")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        if task.isPinned {
                            Image(systemName: "pin.fill").font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        if task.hasTime, let d = task.date {
                            Label(d.formatted(date: .omitted, time: .shortened), systemImage: "clock.badge")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        ForEach(task.tags.prefix(3), id: \.self) { tag in
                            Text("#\(tag.lowercased())")
                                .font(.system(.caption, weight: .semibold))
                                .foregroundStyle(DS.inkSoft)
                        }
                        if isBlocked {
                            Label("Заблокирована", systemImage: "lock.fill")
                                .font(.caption).foregroundStyle(DS.red)
                        }
                        if let minutes = task.timeEstimateMinutes {
                            Label("\(minutes) мин", systemImage: "clock")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        if let next = task.nextSubtask {
                            Label("Далее: \(next.title)", systemImage: "arrow.right")
                                .font(.caption).foregroundStyle(DS.inkSoft).lineLimit(1)
                        } else if !task.subtasks.isEmpty {
                            Label("\(task.subtasks.filter { $0.status.group == .complete }.count)/\(task.subtasks.count)", systemImage: "list.bullet")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }
                }
                Spacer(minLength: 0)
                if task.deadlineBadge != .none && task.deadlineBadge != .onTrack && !(task.isToday && task.deadlineBadge.title == "Сегодня") {
                    Text(task.deadlineBadge.title)
                        .font(.system(.caption, weight: .semibold))
                        .foregroundStyle(task.deadlineBadge.color)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    NavigationStack { DashboardView() }
        .modelContainer(PreviewData.container)
}
