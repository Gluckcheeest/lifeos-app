import SwiftUI
import SwiftData

/// Карточка идеи/проекта: свойства, вопросы-раскадровка, выводы, задачи.
struct IdeaEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var goals: [Goal]
    @Query private var lifeAreas: [LifeArea]

    private let existingIdea: Idea?

    static let categoryOptions = ["Бизнес", "Контент", "Обучение", "Здоровье", "Финансы", "Путешествия", "Технологии"]

    @State private var title: String
    @State private var status: IdeaStatus
    @State private var priority: PriorityLevel?
    @State private var impact: ImpactEffortLevel?
    @State private var effort: ImpactEffortLevel?
    @State private var source: IdeaSource?
    @State private var categories: Set<String>
    @State private var ideaDescription: String
    @State private var hypothesis: String
    @State private var problem: String
    @State private var potentialEffect: String
    @State private var successCriteria: String
    @State private var risks: String
    @State private var outcomes: String
    @State private var showOutcomes: Bool
    @State private var selectedGoal: Goal?
    @State private var selectedLifeArea: LifeArea?
    @State private var newTask = ""

    init(idea: Idea?) {
        self.existingIdea = idea
        _title = State(initialValue: idea?.title ?? "")
        _status = State(initialValue: idea?.status ?? .notStarted)
        _priority = State(initialValue: idea?.priority)
        _impact = State(initialValue: idea?.impact)
        _effort = State(initialValue: idea?.effort)
        _source = State(initialValue: idea?.source)
        _categories = State(initialValue: Set(idea?.categories ?? []))
        _ideaDescription = State(initialValue: idea?.ideaDescription ?? "")
        _hypothesis = State(initialValue: idea?.hypothesis ?? "")
        _problem = State(initialValue: idea?.problem ?? "")
        _potentialEffect = State(initialValue: idea?.potentialEffect ?? "")
        _successCriteria = State(initialValue: idea?.successCriteria ?? "")
        _risks = State(initialValue: idea?.risks ?? "")
        _outcomes = State(initialValue: idea?.outcomes ?? "")
        _showOutcomes = State(initialValue: idea?.showOutcomes ?? false)
        _selectedGoal = State(initialValue: idea?.goal)
        _selectedLifeArea = State(initialValue: idea?.lifeArea)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .ideas, icon: "lightbulb.fill", caption: "Идея", title: title.isEmpty ? "Новая идея" : title)
                headerCard
                statusCard
                propertiesCard
                categoriesCard
                questionsCard
                if status.group == .complete { outcomesCard }
                if let existingIdea { tasksCard(existingIdea); datesCard(existingIdea) }
                if let existingIdea {
                    Button(role: .destructive) {
                        modelContext.delete(existingIdea); try? modelContext.save(); dismiss()
                    } label: {
                        Label("Удалить идею", systemImage: "trash").font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(DS.red).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }.buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(existingIdea == nil ? "Новая идея" : "Идея")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if existingIdea == nil { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save).fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    // MARK: Cards

    private var headerCard: some View {
        HStack(alignment: .top, spacing: DS.s16) {
            if let existingIdea {
                ZStack {
                    ProgressRing(value: existingIdea.progress, lineWidth: 8, color: DS.accent)
                    Text("\(Int(existingIdea.progress * 100))%").font(DS.number(16))
                }.frame(width: 64, height: 64)
            }
            TextField("Название идеи", text: $title, axis: .vertical).font(DS.title(24))
        }
        .card().appear(1)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            label("Статус")
            FlowLayout(spacing: 6) {
                ForEach(IdeaStatus.allCases) { st in
                    Button { withAnimation(DS.Motion.tap) { setStatus(st) } } label: {
                        Chip(text: st.title, color: st.group.tint, filled: status == st)
                    }.buttonStyle(PressStyle())
                }
            }
            .sensoryFeedback(.selection, trigger: status)
            if existingIdea != nil {
                HStack(spacing: 8) {
                    action("Начать", "play.fill", show: status != .inProgress && status.group != .complete) { setStatus(.inProgress) }
                    action("Пауза", "pause.fill", show: status == .inProgress) { setStatus(.onHold) }
                    action("Закрыть", "checkmark", show: status.group != .complete) { setStatus(.complete) }
                    action("Вернуть", "arrow.uturn.backward", show: status.group == .complete) { setStatus(.notStarted) }
                }
            }
        }
        .card().appear(2)
    }

    private func action(_ t: String, _ icon: String, show: Bool, run: @escaping () -> Void) -> some View {
        Group {
            if show {
                Button { withAnimation(DS.Motion.tap, run) } label: {
                    Label(t, systemImage: icon).font(.system(.footnote, weight: .semibold)).lineLimit(1)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(DS.surfaceHigh, in: Capsule()).foregroundStyle(DS.ink)
                }.buttonStyle(PressStyle())
            }
        }
    }

    private var propertiesCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            label("Приоритет")
            segment(PriorityLevel.allCases, selection: $priority, title: { $0.title })
            Divider().overlay(DS.line)
            label("Влияние")
            segment(ImpactEffortLevel.allCases, selection: $impact, title: { $0.title })
            label("Усилия")
            segment(ImpactEffortLevel.allCases, selection: $effort, title: { $0.title })
            Divider().overlay(DS.line)
            row("Источник") {
                Picker("Источник", selection: $source) {
                    Text("Не указан").tag(IdeaSource?.none)
                    ForEach(IdeaSource.allCases) { Text($0.title).tag(IdeaSource?.some($0)) }
                }.labelsHidden().tint(DS.inkSoft)
            }
            row("Цель") {
                Picker("Цель", selection: $selectedGoal) {
                    Text("Нет").tag(Goal?.none)
                    ForEach(goals) { Text($0.title).tag(Goal?.some($0)) }
                }.labelsHidden().tint(DS.inkSoft)
            }
            row("Сфера жизни") {
                Picker("Сфера", selection: $selectedLifeArea) {
                    Text("Нет").tag(LifeArea?.none)
                    ForEach(lifeAreas) { Text($0.name).tag(LifeArea?.some($0)) }
                }.labelsHidden().tint(DS.inkSoft)
            }
        }
        .card().appear(3)
    }

    private func segment<T: Identifiable & Equatable>(_ all: [T], selection: Binding<T?>, title: @escaping (T) -> String) -> some View {
        HStack(spacing: 6) {
            ForEach(all) { item in
                let on = selection.wrappedValue == item
                Button { withAnimation(DS.Motion.tap) { selection.wrappedValue = on ? nil : item } } label: {
                    Text(title(item)).font(.system(.footnote, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .foregroundStyle(on ? DS.bg : DS.ink)
                        .background(on ? DS.ink : DS.surfaceHigh, in: Capsule())
                }.buttonStyle(PressStyle())
            }
        }
    }

    private func row<C: View>(_ t: String, @ViewBuilder content: () -> C) -> some View {
        HStack { label(t); Spacer(); content() }
    }

    private var categoriesCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            label("Категории")
            FlowLayout(spacing: 6) {
                ForEach(Self.categoryOptions, id: \.self) { c in
                    Button {
                        withAnimation(DS.Motion.tap) {
                            if categories.contains(c) { categories.remove(c) } else { categories.insert(c) }
                        }
                    } label: { Chip(text: c, color: DS.blue, filled: categories.contains(c)) }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .card().appear(4)
    }

    private var questionsCard: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            field("Описание / концепт", "Суть в двух словах", $ideaDescription)
            field("Проблема", "Какую проблему решает?", $problem)
            field("Гипотеза", "Если сделать X, то получится Y", $hypothesis)
            field("Потенциальный эффект", "Что изменится, если получится?", $potentialEffect)
            field("Критерии успеха", "Как поймём, что получилось?", $successCriteria)
            field("Риски и зависимости", "Что может помешать?", $risks)
        }
        .card().appear(5)
    }

    private func field(_ t: String, _ ph: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            label(t)
            TextField(ph, text: text, axis: .vertical).lineLimit(1...8)
        }
    }

    private var outcomesCard: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Toggle(isOn: $showOutcomes.animation(DS.Motion.tap)) { label("Выводы") }.tint(DS.accent)
            if showOutcomes {
                TextField("Что получилось, чему научились", text: $outcomes, axis: .vertical).lineLimit(2...10)
            }
        }
        .card().appear(6)
    }

    private func tasksCard(_ idea: Idea) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                label("Задачи")
                Spacer()
                Text("\(idea.tasks.filter { $0.status.group == .complete }.count)/\(idea.tasks.count)")
                    .font(DS.number(13)).foregroundStyle(DS.inkSoft)
            }
            ForEach(idea.tasks.sorted { $0.createdAt < $1.createdAt }) { IdeaTaskRow(task: $0) }
            HStack {
                Image(systemName: "plus").foregroundStyle(DS.inkSoft)
                TextField("Добавить задачу", text: $newTask).submitLabel(.done).onSubmit { addTask(idea) }
            }.padding(.top, 4)
        }
        .card().appear(7)
    }

    private func datesCard(_ idea: Idea) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            dateRow("Добавлено", idea.dateAdded)
            if let s = idea.dateStarted { dateRow("Начато", s) }
            if let f = idea.dateFinished { dateRow("Закончено", f) }
        }
        .card().appear(8)
    }

    private func dateRow(_ t: String, _ d: Date) -> some View {
        HStack {
            label(t); Spacer()
            Text(d.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated).year())).font(.subheadline).foregroundStyle(DS.inkSoft)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
    }

    // MARK: Actions

    private func setStatus(_ st: IdeaStatus) {
        status = st
        guard let idea = existingIdea else { return }
        switch st {
        case .inProgress: idea.start()
        case .onHold: idea.pause()
        case .complete: idea.finish(); showOutcomes = true
        default: idea.status = st
        }
        try? modelContext.save()
    }

    private func addTask(_ idea: Idea) {
        let text = newTask.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        modelContext.insert(TaskItem(title: text, idea: idea))
        try? modelContext.save()
        newTask = ""
    }

    private func save() {
        let idea = existingIdea ?? Idea(title: title)
        idea.title = title.trimmingCharacters(in: .whitespaces)
        if existingIdea == nil { idea.status = status }
        idea.priority = priority
        idea.impact = impact
        idea.effort = effort
        idea.source = source
        idea.categories = Self.categoryOptions.filter(categories.contains)
        idea.ideaDescription = ideaDescription
        idea.hypothesis = hypothesis
        idea.problem = problem
        idea.potentialEffect = potentialEffect
        idea.successCriteria = successCriteria
        idea.risks = risks
        idea.outcomes = outcomes
        idea.showOutcomes = showOutcomes
        idea.goal = selectedGoal
        idea.lifeArea = selectedLifeArea
        if existingIdea == nil { modelContext.insert(idea) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Идея сохранена", icon: "lightbulb.fill")
        dismiss()
    }
}

private struct IdeaTaskRow: View {
    @Bindable var task: TaskItem
    @Environment(\.modelContext) private var modelContext
    var body: some View {
        Button {
            withAnimation(DS.Motion.tap) { task.toggleDone(in: modelContext) }
        } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: task.status.group == .complete ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.status.group == .complete ? DS.green : DS.inkSoft)
                Text(task.title).foregroundStyle(DS.ink).strikethrough(task.status.group == .complete)
                Spacer()
            }.padding(.vertical, 4)
        }.buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { IdeaEditView(idea: nil) }
        .modelContainer(PreviewData.container)
}
