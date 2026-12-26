import SwiftUI
import SwiftData

/// План на 12 недель: видение, действия недели и разбор.
struct Plan12View: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plan12.createdAt, order: .reverse) private var plans: [Plan12]
    @State private var editing = false
    @State private var week = 1
    @State private var picked = false
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "12 недель", subtitle: plans.first.map { $0.title } ?? "Короткий забег к большой цели") {
                    CircleIconButton(systemImage: plans.isEmpty ? "plus" : "pencil") { editing = true }
                }
                if let plan = plans.first {
                    content(plan)
                } else {
                    EmptyHint(systemImage: "flag.checkered", text: "Двенадцать недель вместо года: одно видение, несколько повторяющихся действий и разбор каждой недели.").card()
                    PillButton(title: "Составить план", systemImage: "flag.checkered", prominent: true) { editing = true }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .sheet(isPresented: $editing) {
            Plan12EditorSheet(plan: plans.first)
        }
        .onAppear { selectCurrentWeek() }
    }

    private func selectCurrentWeek() {
        guard !picked, let plan = plans.first else { return }
        week = min(max(plan.currentWeek, 1), Plan12.weeks)
    }

    @ViewBuilder
    private func content(_ plan: Plan12) -> some View {
        let cw = plan.currentWeek
        let caption = cw == 0 ? "Старт скоро" : (cw > Plan12.weeks ? "План завершён" : "Неделя \(cw) из \(Plan12.weeks)")
        AuroraHero(gamma: .goals, caption: caption, value: "\(Int((plan.overall * 100).rounded()))%",
                   subtitle: "среднее выполнение действий", progress: plan.overall, icon: "flag.checkered")
            .appear(0)

        if !plan.vision.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("ВИДЕНИЕ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                Text(plan.vision).font(.body).foregroundStyle(DS.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .appear(1)
        }

        weekStrip(plan)

        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text("Неделя \(week)").font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                Spacer()
                Text("\(Int((plan.score(week: week) * 100).rounded()))%").font(DS.number(20)).foregroundStyle(DS.inkSoft)
            }
            if plan.tactics.isEmpty {
                Text("Добавь действия через карандаш сверху.").font(.subheadline).foregroundStyle(DS.inkSoft)
            }
            ForEach(Array(plan.tactics.enumerated()), id: \.offset) { index, text in
                let done = plan.isDone(week: week, tactic: index)
                Button {
                    withAnimation(DS.Motion.tap) { plan.toggle(week: week, tactic: index) }
                } label: {
                    HStack(spacing: DS.s12) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 24))
                            .foregroundStyle(done ? DS.green : DS.inkSoft)
                        Text(text).font(.body).foregroundStyle(DS.ink).strikethrough(done, color: DS.inkSoft)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .sensoryFeedback(.selection, trigger: done)
            }
        }
        .card()
        .appear(2)

        VStack(alignment: .leading, spacing: DS.s8) {
            Text("РАЗБОР НЕДЕЛИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            TextField("Что получилось, что мешало, что изменить", text: Binding(
                get: { plan.review(week: week) },
                set: { plan.setReview(week: week, text: $0) }
            ), axis: .vertical)
                .lineLimit(3...8)
                .font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .appear(3)
    }

    private func weekStrip(_ plan: Plan12) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.s8) {
                ForEach(1...Plan12.weeks, id: \.self) { w in
                    let score = plan.score(week: w)
                    let selected = w == week
                    Button {
                        picked = true
                        withAnimation(DS.Motion.tap) { week = w }
                    } label: {
                        VStack(spacing: 4) {
                            Text("\(w)").font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(selected ? DS.onLime : DS.ink)
                            Capsule().fill(selected ? DS.onLime.opacity(0.5) : DS.green.opacity(0.25 + 0.75 * score))
                                .frame(width: 18, height: 4)
                        }
                        .frame(width: 44, height: 52)
                        .background(selected ? DS.lime : DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollClipDisabled()
    }
}

struct Plan12EditorSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let plan: Plan12?
    @State private var title = ""
    @State private var vision = ""
    @State private var start = Date()
    @State private var tactics: [String] = [""]
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Название") { TextField("Например: запустить курс", text: $title) }
                Section("Видение через 12 недель") {
                    TextField("Как выглядит успех", text: $vision, axis: .vertical).lineLimit(2...6)
                }
                Section("Начало") { DatePicker("Старт", selection: $start, displayedComponents: .date).environment(\.locale, DS.ru) }
                Section("Действия каждую неделю") {
                    ForEach(tactics.indices, id: \.self) { i in
                        TextField("Действие", text: $tactics[i])
                    }
                    .onDelete { tactics.remove(atOffsets: $0); if tactics.isEmpty { tactics = [""] } }
                    Button("Добавить действие") { tactics.append("") }
                }
                if plan != nil {
                    Section {
                        Button("Удалить план", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .glassForm()
            .navigationTitle(plan == nil ? "Новый план" : "План")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Удалить план целиком?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) {
                    if let plan { modelContext.delete(plan) }
                    dismiss()
                }
            }
        }
        .onAppear {
            guard let plan else { return }
            title = plan.title; vision = plan.vision; start = plan.startDate
            tactics = plan.tactics.isEmpty ? [""] : plan.tactics
        }
    }

    private func save() {
        let clean = tactics.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let target = plan ?? Plan12()
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.vision = vision
        target.startDate = start
        target.tactics = clean
        if plan == nil { modelContext.insert(target) }
        dismiss()
    }
}
