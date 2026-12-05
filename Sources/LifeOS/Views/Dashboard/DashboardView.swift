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
    @FocusState private var quickFocused: Bool

    private var assistant: PersonalAssistant { assistants.first ?? PersonalAssistant() }
    private var todayTasks: [TaskItem] { allTasks.filter { $0.isToday && $0.status.group != .complete } }
    private var doneToday: [TaskItem] { allTasks.filter { $0.isToday && $0.status.group == .complete } }
    private var overdueTasks: [TaskItem] { allTasks.filter { $0.deadlineBadge == .overdue } }
    private var focusGoals: [Goal] { goals.filter { $0.isFocus && $0.status.group != .complete } }
    private var activeIdeas: [Idea] { ideas.filter { $0.status.group == .inProgress } }
    private var habitToday: HabitDay? { days.first(where: \.isToday) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s24) {
                header
                assistantCard
                if !overdueTasks.isEmpty { overdueCard }
                todaySection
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

    // MARK: Header

    private var header: some View {
        ScreenHeader(title: greeting, subtitle: Date.now.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)))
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

    // MARK: Ассистент

    private var assistantCard: some View {
        HStack(alignment: .center, spacing: DS.s16) {
            ZStack {
                ProgressRing(value: habitToday?.progress ?? 0, lineWidth: 8)
                VStack(spacing: 0) {
                    Text("\(Int((habitToday?.progress ?? 0) * 100))")
                        .font(DS.number(24))
                        .contentTransition(.numericText(value: habitToday?.progress ?? 0))
                    Text("привычки")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(DS.inkSoft)
                }
            }
            .frame(width: 84, height: 84)

            VStack(alignment: .leading, spacing: 6) {
                Text(assistant.quote.isEmpty ? "Один шаг сегодня лучше десяти планов на завтра." : assistant.quote)
                    .font(.system(.callout, design: .serif).italic())
                    .foregroundStyle(DS.ink)
                    .fixedSize(horizontal: false, vertical: true)
                FlowLayout(spacing: 6) {
                    Chip(text: "Энергия \(EnergyLevel.emoji(habitToday?.energyLevel))", color: DS.accent)
                    Chip(text: "\(todayTasks.count) задач", color: DS.blue)
                }
            }
        }
        .card()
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
                                    .font(.system(.subheadline, design: .serif, weight: .semibold))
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
                withAnimation(DS.Motion.tap) {
                    task.status = task.status.group == .complete ? .notStarted : .complete
                }
                try? modelContext.save()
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
