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
    @Query private var allBooks: [Book]
    @Query private var reflections: [WeeklyReflection]
    @Query private var contents: [ContentItem]

    @State private var tick = 0
    @State private var quickTitle = ""
    @FocusState private var quickFocused: Bool

    private var assistant: PersonalAssistant { assistants.first ?? PersonalAssistant() }
    private var todayTasks: [TaskItem] { allTasks.filter { $0.isToday && $0.status.group != .complete } }
    private var doneToday: [TaskItem] { allTasks.filter { $0.isToday && $0.status.group == .complete } }
    private var booksThisYear: Int {
        allBooks.filter { $0.progress == .finished && ($0.finishedDate.map { Calendar.current.isDate($0, equalTo: .now, toGranularity: .year) } ?? false) }.count
    }
    private var overdueTasks: [TaskItem] { allTasks.filter { $0.deadlineBadge == .overdue } }
    private var focusGoals: [Goal] { goals.filter { $0.isFocus && $0.status.group != .complete } }
    private var activeIdeas: [Idea] { ideas.filter { $0.status.group == .inProgress } }
    private var habitToday: HabitDay? { days.first(where: \.isToday) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s24) {
                hero
                bentoRow
                moodCard
                if !overdueTasks.isEmpty { overdueCard }
                todaySection
                PetTodayCard()
                if !focusGoals.isEmpty { goalsSection }
                if !activeIdeas.isEmpty { ideasSection }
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
        .onAppear(perform: ensureAssistantExists)
    }

    // MARK: Hero

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 30, style: .continuous).fill(DS.accentGradient)
            Circle().fill(.white.opacity(0.22)).frame(width: 220).blur(radius: 40).offset(x: 150, y: -70)
            Circle().fill(Color(red: 0.55, green: 0.25, blue: 0.95).opacity(0.45)).frame(width: 200).blur(radius: 50).offset(x: -80, y: 90)
            VStack(alignment: .leading, spacing: 10) {
                Text(Date.now.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).uppercased())
                    .font(.system(.caption, weight: .bold)).tracking(1.2).foregroundStyle(.white.opacity(0.8))
                Text(greeting)
                    .font(DS.display(38)).tracking(-1).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(assistant.quote.isEmpty ? "Один шаг сегодня лучше десяти планов на завтра." : assistant.quote)
                    .font(.system(.subheadline, weight: .medium)).foregroundStyle(.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(DS.s24)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .shadow(color: DS.accent.opacity(0.35), radius: 24, y: 12)
        .padding(.top, DS.s8)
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
        return assistant.name.isEmpty ? part : "\(part),\n\(assistant.name)"
    }

    // MARK: Bento

    private var bentoRow: some View {
        let total = doneToday.count + todayTasks.count
        let taskProgress = total == 0 ? 0 : Double(doneToday.count) / Double(total)
        return VStack(spacing: DS.s12) {
            HStack(spacing: DS.s12) {
                NavigationLink { HabitsTodayView().warmScreen() } label: {
                    tile(title: "Привычки", value: Int((habitToday?.progress ?? 0) * 100), unit: "%", progress: habitToday?.progress ?? 0, gamma: .habits, icon: "flame.fill", tl: 30, tr: 30, br: 30, bl: 14)
                }.buttonStyle(PressStyle())
                tile(title: "Задачи", value: doneToday.count, unit: "/\(total)", progress: taskProgress, gamma: .tasks, icon: "checkmark.seal.fill", tl: 30, tr: 14, br: 44, bl: 30)
            }
            HStack(spacing: DS.s12) {
                miniStat(icon: "bolt.fill", title: "Энергия", value: EnergyLevel.emoji(habitToday?.energyLevel), gamma: .energy, tl: 22, tr: 22, br: 22, bl: 36)
                miniStat(icon: "target", title: "В фокусе", value: "\(focusGoals.count)", gamma: .goals, tl: 22, tr: 36, br: 22, bl: 22)
                miniStat(icon: "lightbulb.fill", title: "Идеи", value: "\(activeIdeas.count)", gamma: .ideas, tl: 36, tr: 22, br: 22, bl: 22)
            }
            HStack(spacing: DS.s12) {
                NavigationLink { ReflectionsView().warmScreen() } label: { reflectionTile }.buttonStyle(PressStyle())
                NavigationLink { ContentPlanView().warmScreen() } label: { nextPostTile }.buttonStyle(PressStyle())
            }
            Label("Прочитано книг за год: \(booksThisYear)", systemImage: "books.vertical")
                .font(.footnote).foregroundStyle(DS.inkSoft)
        }
    }

    // MARK: Рефлексия недели и ближайшая публикация

    private var reflectionFilled: Int {
        reflections.first(where: { $0.weekStart == WeeklyReflection.monday(of: .now) })?.filledCount ?? 0
    }

    private var reflectionTile: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "square.and.pencil").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
            Text("\(reflectionFilled)/11").font(DS.number(24)).foregroundStyle(.white)
            Text("Рефлексия недели").font(.caption).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.habits, tl: 26, tr: 14, br: 26, bl: 26)
    }

    private var nextPost: ContentItem? {
        let start = Calendar.current.startOfDay(for: .now)
        return contents
            .filter { $0.status != "Опубликовано" && ($0.publishDate ?? .distantPast) >= start }
            .min { ($0.publishDate ?? .distantFuture) < ($1.publishDate ?? .distantFuture) }
    }

    private var nextPostTile: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "mic.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
            Text(nextPost.map { $0.topic.isEmpty ? "Без темы" : $0.topic } ?? "Ничего не запланировано")
                .font(.system(.subheadline, weight: .semibold)).foregroundStyle(.white).lineLimit(2).multilineTextAlignment(.leading)
            Text(nextPost?.publishDate.map { $0.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)) } ?? "Контент-план")
                .font(.caption).foregroundStyle(.white.opacity(0.85))
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.tasks, tl: 14, tr: 26, br: 26, bl: 26)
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

    private func tile(title: String, value: Int, unit: String, progress: Double, gamma: Gamma, icon: String, tl: CGFloat, tr: CGFloat, br: CGFloat, bl: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(spacing: 6) {
                Image(systemName: icon).symbolEffect(.bounce, value: value)
                Text(title).font(.system(.footnote, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(0.9))
            ZStack {
                ProgressRing(value: progress, lineWidth: 9, color: .white)
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    DotNumber(text: "\(value)", dot: 5, color: .white)
                    Text(unit).font(.system(.caption, weight: .semibold)).opacity(0.8)
                }
                .foregroundStyle(.white)
            }
            .frame(height: 104)
            .frame(maxWidth: .infinity)
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(gamma, tl: tl, tr: tr, br: br, bl: bl)
    }

    private func miniStat(icon: String, title: String, value: String, gamma: Gamma, tl: CGFloat, tr: CGFloat, br: CGFloat, bl: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
            Text(value).font(DS.number(24)).foregroundStyle(.white).lineLimit(1)
            Text(title).font(.caption).foregroundStyle(.white.opacity(0.85))
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(gamma, tl: tl, tr: tr, br: br, bl: bl)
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
                TextField("Быстро добавить задачу", text: $quickTitle)
                    .focused($quickFocused)
                    .submitLabel(.done)
                    .onSubmit(addQuick)
            }
            .padding(.horizontal, DS.s16)
            .padding(.vertical, 14)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))

            if todayTasks.isEmpty && doneToday.isEmpty {
                EmptyHint(systemImage: "sun.max", text: "На сегодня пусто. Добавь задачу выше — или выдохни.")
                    .card()
            } else {
                VStack(spacing: 0) {
                    ForEach(todayTasks) { task in
                        TaskLine(task: task) { tick += 1 }
                        Divider().overlay(DS.line)
                    }
                    ForEach(doneToday) { task in
                        TaskLine(task: task) { tick += 1 }
                        Divider().overlay(DS.line)
                    }
                }
                .padding(.horizontal, DS.s16)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
            }
        }
    }

    private func addQuick() {
        let title = quickTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        withAnimation(DS.Motion.move) {
            let task = TaskItem(title: title, date: .now)
            modelContext.insert(task)
            try? modelContext.save()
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
                    .foregroundStyle(task.status.group == .complete ? DS.green : task.status.group.tint)
                    .contentTransition(.symbolEffect(.replace))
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
                    HStack(spacing: 6) {
                        ForEach(task.tags.prefix(3), id: \.self) { tag in
                            Chip(text: tag.capitalized, color: TaskTag.color(tag))
                        }
                        if isBlocked {
                            Label("Заблокирована", systemImage: "lock.fill")
                                .font(.caption).foregroundStyle(DS.red)
                        }
                        if let minutes = task.timeEstimateMinutes {
                            Label("\(minutes) мин", systemImage: "clock")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        if !task.subtasks.isEmpty {
                            Label("\(task.subtasks.filter { $0.status.group == .complete }.count)/\(task.subtasks.count)", systemImage: "list.bullet")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }
                }
                Spacer(minLength: 0)
                if task.deadlineBadge != .none && task.deadlineBadge != .onTrack {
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
