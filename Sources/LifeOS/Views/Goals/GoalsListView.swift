import SwiftUI
import SwiftData

/// «Цели»: фильтр по промежутку, фокус сверху, карточки с кольцом прогресса.
struct GoalsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Goal.deadline) private var goals: [Goal]
    @State private var isPresentingNewGoal = false
    @State private var scope: GoalScope?
    @State private var showDone = false

    private var visible: [Goal] {
        goals.filter { g in
            (scope == nil || g.scope == scope) && (showDone ? g.status.group == .complete : g.status.group != .complete)
        }
        .sorted { ($0.isFocus ? 0 : 1, $0.deadline ?? .distantFuture) < ($1.isFocus ? 0 : 1, $1.deadline ?? .distantFuture) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Цели", subtitle: "\(visible.count) \(showDone ? "завершено" : "активных")") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewGoal = true }
                }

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

                if visible.isEmpty {
                    EmptyHint(systemImage: "target", text: "Целей здесь пока нет. Нажми «+», чтобы поставить первую.").card()
                } else {
                    ForEach(visible) { goal in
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
                ProgressRing(value: goal.progress, lineWidth: 7, color: goal.status.group == .complete ? DS.green : DS.accent)
                Text("\(Int(goal.progress * 100))%")
                    .font(DS.number(13))
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    if goal.isFocus { Image(systemName: "flame.fill").foregroundStyle(DS.accent).font(.caption) }
                    Text(goal.title)
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(DS.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                HStack(spacing: 6) {
                    Chip(text: goal.scope.title, color: DS.blue)
                    Chip(text: goal.status.title, color: goal.status.group.tint)
                    if let area = goal.lifeArea { Chip(text: area.name, color: DS.purple) }
                }
                if let deadline = goal.deadline {
                    Label(deadline.formatted(.dateTime.day().month(.abbreviated).year()), systemImage: "calendar")
                        .font(.caption).foregroundStyle(DS.inkSoft)
                }
            }
            Spacer(minLength: 0)
        }
        .card()
    }
}

/// Add/edit form for a single goal.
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
        Form {
            Section("Цель") {
                TextField("Название цели", text: $title)
                Picker("Промежуток", selection: $scope) {
                    ForEach(GoalScope.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Фокус", isOn: $isFocus)
            }
            Section("Статус") {
                Picker("Статус", selection: $status) {
                    ForEach(GoalStatus.allCases) { Text($0.title).tag($0) }
                }
                Picker("Сложность", selection: $complexity) {
                    Text("Не указана").tag(TaskComplexity?.none)
                    ForEach(TaskComplexity.allCases) { Text($0.title).tag(TaskComplexity?.some($0)) }
                }
                Toggle("Есть дедлайн", isOn: $hasDeadline)
                if hasDeadline {
                    DatePicker("Дедлайн", selection: $deadline, displayedComponents: .date)
                }
            }
            Section("Сфера жизни") {
                Picker("Сфера жизни", selection: $selectedLifeArea) {
                    Text("Нет").tag(LifeArea?.none)
                    ForEach(lifeAreas) { area in
                        Text(area.name).tag(LifeArea?.some(area))
                    }
                }
            }
        }
        .navigationTitle(existingGoal == nil ? "Новая цель" : "Цель")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let goal = existingGoal ?? Goal(title: title)
        goal.title = title
        goal.status = status
        goal.scope = scope
        goal.isFocus = isFocus
        goal.complexity = complexity
        goal.deadline = hasDeadline ? deadline : nil
        goal.lifeArea = selectedLifeArea

        if existingGoal == nil {
            modelContext.insert(goal)
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    GoalsListView()
        .modelContainer(PreviewData.container)
}
