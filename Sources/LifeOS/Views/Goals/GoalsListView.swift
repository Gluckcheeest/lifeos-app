import SwiftUI
import SwiftData

/// «Цели»: фильтр по промежутку, фокус сверху, карточки с кольцом прогресса.
struct GoalsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Goal.deadline) private var goals: [Goal]
    @State private var isPresentingNewGoal = false
    @State private var scope: GoalScope?
    @State private var showDone = false

    init(initialScope: GoalScope? = nil) { _scope = State(initialValue: initialScope) }

    private var visible: [Goal] {
        goals.filter { g in
            (scope == nil || g.scope == scope) && (showDone ? g.status.group == .complete : g.status.group != .complete)
        }
        .sorted { ($0.isFocus ? 0 : 1, $0.deadline ?? .distantFuture) < ($1.isFocus ? 0 : 1, $1.deadline ?? .distantFuture) }
    }

    private var groups: [(title: String, goals: [Goal])] {
        guard showDone else { return [("", visible)] }
        let cal = Calendar.current
        let grouped = Dictionary(grouping: visible) { goal -> Date in
            let d = goal.deadline ?? goal.createdAt
            return cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? d
        }
        return grouped.keys.sorted(by: >).map { key in
            (key.formatted(.dateTime.locale(DS.ru).month(.wide).year()).capitalized, grouped[key] ?? [])
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Цели", subtitle: "\(visible.count) \(showDone ? "завершено" : "активных")") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewGoal = true }
                }
                AuroraHero(gamma: .goals, caption: showDone ? "Завершено" : "Активные цели", value: "\(visible.count)",
                           subtitle: visible.isEmpty ? "Поставь первую цель" : "средний прогресс",
                           progress: visible.isEmpty ? nil : visible.map(\.progress).reduce(0, +) / Double(visible.count), icon: "target")
                    .appear(0)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s8) {
                        scopeChip("Все", nil)
                        ForEach(GoalScope.allCases) { scopeChip($0.title, $0) }
                        Button {
                            withAnimation(DS.Motion.tap) { showDone.toggle() }
                        } label: {
                            Chip(text: "Завершённые", color: DS.green, filled: showDone)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .scrollClipDisabled()

                if scope == .year && !showDone && !visible.isEmpty { yearPace.appear(1) }

                if visible.isEmpty {
                    EmptyHint(systemImage: "target", text: "Целей здесь пока нет. Нажми «+», чтобы поставить первую.").card()
                } else {
                    ForEach(groups, id: \.title) { group in
                        if showDone {
                            Text(group.title).font(DS.title(18)).foregroundStyle(DS.inkSoft).padding(.horizontal, 4).padding(.top, 4)
                        }
                        ForEach(group.goals) { goal in
                        NavigationLink(value: goal) { GoalCard(goal: goal) }
                            .buttonStyle(PressStyle())
                            .contextMenu {
                                Button(goal.isFocus ? "Убрать из фокуса" : "В фокус", systemImage: "flame") {
                                    goal.isFocus.toggle(); try? modelContext.save()
                                }
                                Button("Удалить", systemImage: "trash", role: .destructive) {
                                    modelContext.delete(goal); try? modelContext.save()
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Goal.self) { GoalEditView(goal: $0) }
        .sheet(isPresented: $isPresentingNewGoal) {
            NavigationStack { GoalEditView(goal: nil) }
        }
    }

    /// Сравнение: сколько года прошло и насколько продвинулись годовые цели.
    private var yearPace: some View {
        let cal = Calendar.current
        let now = Date()
        let start = cal.date(from: cal.dateComponents([.year], from: now)) ?? now
        let end = cal.date(byAdding: .year, value: 1, to: start) ?? now
        let elapsed = min(max(now.timeIntervalSince(start) / max(end.timeIntervalSince(start), 1), 0), 1)
        let progress = visible.map(\.progress).reduce(0, +) / Double(max(visible.count, 1))
        let daysLeft = max(0, cal.dateComponents([.day], from: now, to: end).day ?? 0)
        let ahead = progress - elapsed
        let verdict = ahead >= 0.03 ? "Идёшь впереди графика" : (ahead <= -0.12 ? "Пора ускориться" : "Идёшь в ритме года")
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text("ТЕМП ГОДА").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                Spacer()
                Text("осталось \(daysLeft) дн.").font(.caption).foregroundStyle(DS.inkSoft)
            }
            paceBar(title: "Прошло времени", value: elapsed, color: DS.gray)
            paceBar(title: "Выполнено по целям", value: progress, color: DS.green)
            Text(verdict).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func paceBar(title: String, value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption).foregroundStyle(DS.inkSoft)
                Spacer()
                Text("\(Int((value * 100).rounded()))%").font(DS.number(14)).foregroundStyle(DS.ink)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(DS.line)
                    Capsule().fill(color).frame(width: max(6, geo.size.width * value))
                }
            }
            .frame(height: 8)
        }
    }

    private func scopeChip(_ title: String, _ value: GoalScope?) -> some View {
        Button {
            withAnimation(DS.Motion.tap) { scope = value }
        } label: {
            Chip(text: title, color: DS.ink, filled: scope == value)
        }
        .buttonStyle(PressStyle())
    }
}

private struct GoalCard: View {
    let goal: Goal

    var body: some View {
        HStack(spacing: DS.s16) {
            ZStack {
                ProgressRing(value: goal.progress, lineWidth: 7, color: .white)
                Text("\(Int(goal.progress * 100))%")
                    .font(DS.number(13)).foregroundStyle(.white)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    if goal.isFocus { Image(systemName: "flame.fill").foregroundStyle(.white).font(.caption) }
                    Text(goal.title)
                        .font(.system(.headline, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                FlowLayout(spacing: 6) {
                    Chip(text: goal.scope.title, color: .white, onGlow: true)
                    Chip(text: goal.status.title, color: .white, onGlow: true)
                    if let area = goal.lifeArea { Chip(text: area.name, color: .white, onGlow: true) }
                }
                if let deadline = goal.deadline {
                    Label(deadline.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated).year()), systemImage: "calendar")
                        .font(.caption).foregroundStyle(.white.opacity(0.85))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(goal.status.group == .complete ? .money : .goals, tl: 28, tr: 28, br: 40, bl: 28)
        .background {
            if let data = goal.coverData {
                CoverImage(data: data, height: 140)
                    .overlay(LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
        }
    }
}

/// Карточка цели: свойства, прогресс по задачам, связанные задачи и проекты.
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
    @State private var newTask = ""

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
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .goals, icon: "target", caption: "Цель", title: title.isEmpty ? "Новая цель" : title)
                header
                statusCard
                propertiesCard
                if let existingGoal {
                    GoalExtrasCard(goal: existingGoal)
                    tasksCard(existingGoal)
                    if !existingGoal.ideas.isEmpty { ideasCard(existingGoal) }
                    Button(role: .destructive) {
                        modelContext.delete(existingGoal); try? modelContext.save(); dismiss()
                    } label: {
                        Label("Удалить цель", systemImage: "trash").font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(DS.red).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(existingGoal == nil ? "Новая цель" : "Цель")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if existingGoal == nil { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save).fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: DS.s16) {
            if let existingGoal {
                ZStack {
                    ProgressRing(value: existingGoal.progress, lineWidth: 8, color: DS.green)
                    Text("\(Int(existingGoal.progress * 100))%").font(DS.number(16))
                }
                .frame(width: 64, height: 64)
            }
            VStack(alignment: .leading, spacing: 6) {
                TextField("Название цели", text: $title, axis: .vertical).font(DS.title(24))
                Button {
                    withAnimation(DS.Motion.tap) { isFocus.toggle() }
                } label: {
                    Chip(text: isFocus ? "❤️‍🔥 ФОКУС" : "Не в фокусе", color: DS.accent, filled: isFocus)
                }
                .buttonStyle(PressStyle())
                .sensoryFeedback(.selection, trigger: isFocus)
            }
        }
        .card().appear(1)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Статус")
            FlowLayout(spacing: 6) {
                ForEach(GoalStatus.allCases) { st in
                    Button { withAnimation(DS.Motion.tap) { status = st } } label: {
                        Chip(text: st.title, color: st.group.tint, filled: status == st)
                    }.buttonStyle(PressStyle())
                }
            }
        }
        .card().appear(2)
    }

    private var propertiesCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            label("Промежуток")
            HStack(spacing: 6) {
                ForEach(GoalScope.allCases) { sc in
                    Button { withAnimation(DS.Motion.tap) { scope = sc } } label: {
                        Text(sc.title).font(.system(.footnote, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 9)
                            .foregroundStyle(scope == sc ? DS.bg : DS.ink)
                            .background(scope == sc ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }.buttonStyle(PressStyle())
                }
            }
            Divider().overlay(DS.line)
            label("Сложность")
            HStack(spacing: 6) {
                ForEach(TaskComplexity.allCases.filter { $0 != .stage }) { c in
                    Button { withAnimation(DS.Motion.tap) { complexity = complexity == c ? nil : c } } label: {
                        Text(c.title).font(.system(.footnote, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 9)
                            .foregroundStyle(complexity == c ? DS.bg : DS.ink)
                            .background(complexity == c ? DS.ink : DS.surfaceHigh, in: Capsule())
                    }.buttonStyle(PressStyle())
                }
            }
            Divider().overlay(DS.line)
            Toggle(isOn: $hasDeadline.animation(DS.Motion.tap)) { label("Дедлайн") }.tint(DS.accent)
            if hasDeadline {
                DatePicker("Дедлайн", selection: $deadline, displayedComponents: .date)
                    .datePickerStyle(.graphical).tint(DS.accent)
            }
            Divider().overlay(DS.line)
            HStack {
                label("Сфера жизни")
                Spacer()
                Picker("Сфера", selection: $selectedLifeArea) {
                    Text("Нет").tag(LifeArea?.none)
                    ForEach(lifeAreas) { Text($0.name).tag(LifeArea?.some($0)) }
                }
                .labelsHidden().tint(DS.inkSoft)
            }
        }
        .card().appear(3)
    }

    private func tasksCard(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                label("Задачи цели")
                Spacer()
                Text("\(goal.tasks.filter { $0.status.group == .complete }.count)/\(goal.tasks.count)")
                    .font(DS.number(13)).foregroundStyle(DS.inkSoft)
            }
            ForEach(goal.tasks.sorted { $0.createdAt < $1.createdAt }) { task in
                GoalTaskRow(task: task)
            }
            HStack {
                Image(systemName: "plus").foregroundStyle(DS.inkSoft)
                TextField("Добавить задачу", text: $newTask).submitLabel(.done).onSubmit { addTask(goal) }
            }
            .padding(.top, 4)
        }
        .card().appear(4)
    }

    private func ideasCard(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Проекты и идеи")
            ForEach(goal.ideas) { idea in
                HStack {
                    Image(systemName: "lightbulb.fill").foregroundStyle(DS.yellow)
                    Text(idea.title).font(.subheadline)
                    Spacer()
                    Chip(text: idea.status.title, color: idea.status.group.tint)
                }
            }
        }
        .card().appear(5)
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
    }

    private func addTask(_ goal: Goal) {
        let text = newTask.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        modelContext.insert(TaskItem(title: text, goal: goal))
        try? modelContext.save()
        newTask = ""
    }

    private func save() {
        let goal = existingGoal ?? Goal(title: title)
        goal.title = title.trimmingCharacters(in: .whitespaces)
        goal.status = status
        goal.scope = scope
        goal.isFocus = isFocus
        goal.complexity = complexity
        goal.deadline = hasDeadline ? deadline : nil
        goal.lifeArea = selectedLifeArea
        if existingGoal == nil { modelContext.insert(goal) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Цель сохранена", icon: "target")
        dismiss()
    }
}

private struct GoalTaskRow: View {
    @Bindable var task: TaskItem
    @Environment(\.modelContext) private var modelContext
    var body: some View {
        Button {
            withAnimation(DS.Motion.tap) { task.toggleDone(in: modelContext) }
        } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: task.status.group == .complete ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.status.group == .complete ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
                Text(task.title).foregroundStyle(DS.ink).strikethrough(task.status.group == .complete)
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { GoalsListView() }
        .modelContainer(PreviewData.container)
}

/// Обложка и промежуточные шаги цели (Notion «Обложка», «Промежуточные»).
private struct GoalExtrasCard: View {
    @Bindable var goal: Goal
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            if let data = goal.coverData {
                CoverImage(data: data, height: 130).clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
            }
            CoverPicker(data: $goal.coverData) {
                Label(goal.coverData == nil ? "Добавить обложку" : "Сменить обложку", systemImage: "photo").font(.subheadline)
            }
            Text("ПРОМЕЖУТОЧНЫЕ ШАГИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            ForEach(goal.milestones.indices, id: \.self) { i in
                Button {
                    let done = goal.milestones[i].hasPrefix("1|")
                    goal.milestones[i] = (done ? "0|" : "1|") + String(goal.milestones[i].dropFirst(2))
                    try? modelContext.save()
                } label: {
                    HStack {
                        Image(systemName: goal.milestones[i].hasPrefix("1|") ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(goal.milestones[i].hasPrefix("1|") ? DS.green : DS.inkSoft)
                        Text(String(goal.milestones[i].dropFirst(2))).foregroundStyle(DS.ink)
                    }
                }
                .buttonStyle(.plain)
            }
            AddLineField(placeholder: "Добавить шаг") { goal.milestones.append("0|" + $0); try? modelContext.save() }
        }
        .card()
    }
}
