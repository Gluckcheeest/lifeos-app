import SwiftUI
import SwiftData

/// «Когда был последний раз»: стрижка, дантист, замена масла — Aurova помнит за тебя.
struct LastTimeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LastTimeItem.createdAt) private var items: [LastTimeItem]
    @State private var showAdd = false
    @State private var editing: LastTimeItem?
    @State private var tick = 0
    @State private var resetting: LastTimeItem?

    private var sorted: [LastTimeItem] { items.sorted { $0.daysSince > $1.daysSince } }
    private var dueCount: Int { items.filter(\.isDue).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Последний раз", subtitle: items.isEmpty ? "Помнит за тебя" : "\(items.count) \(PetStore.plural(items.count, "дело", "дела", "дел"))") {
                    CircleIconButton(systemImage: "plus") { showAdd = true }
                }

                if let best = items.filter(\.isStreak).max(by: { $0.daysSince < $1.daysSince }) {
                    AuroraHero(
                        gamma: .ideas,
                        caption: "Без этого дольше всего",
                        value: best.daysText,
                        subtitle: best.title,
                        icon: best.icon
                    )
                    .appear(0)
                } else if let top = sorted.first {
                    AuroraHero(
                        gamma: .habits,
                        caption: dueCount > 0 ? "Пора повторить" : "Дольше всего",
                        value: top.agoText,
                        subtitle: top.title,
                        icon: "clock.arrow.circlepath"
                    )
                    .appear(0)
                }

                if items.isEmpty {
                    EmptyHint(systemImage: "clock.arrow.circlepath", text: "Запиши, когда в последний раз ходил к стоматологу или менял масло, — и узнаешь, когда пора снова.").card()
                } else {
                    ForEach(sorted) { row($0) }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: tick)
        .sheet(isPresented: $showAdd) { LastTimeForm(item: nil) }
        .sheet(item: $editing) { LastTimeForm(item: $0) }
        .confirmationDialog("Начать отсчёт заново?", isPresented: Binding(get: { resetting != nil }, set: { if !$0 { resetting = nil } }), titleVisibility: .visible) {
            Button("Начать заново", role: .destructive) {
                if let r = resetting {
                    r.lastDate = .now
                    try? modelContext.save()
                    tick += 1
                }
                resetting = nil
            }
            Button("Отмена", role: .cancel) { resetting = nil }
        }
    }

    private func row(_ item: LastTimeItem) -> some View {
        HStack(spacing: 14) {
            Image(systemName: item.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(LinearGradient(colors: Gamma.habits.colors, startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.system(.headline)).foregroundStyle(DS.ink).lineLimit(1)
                if item.isStreak {
                    Text(item.daysText).font(.footnote.weight(.semibold)).foregroundStyle(DS.ink)
                    if let next = item.nextMilestone {
                        let span = Double(next - item.prevMilestone)
                        ProgressView(value: Double(item.daysSince - item.prevMilestone), total: span)
                            .tint(DS.accent)
                        Text("до \(next) \(PetStore.plural(next, "дня", "дней", "дней"))").font(.caption).foregroundStyle(DS.inkSoft)
                    }
                } else {
                    Text(item.agoText)
                        .font(.footnote.weight(item.isDue ? .semibold : .regular))
                        .foregroundStyle(item.isDue ? DS.red : DS.inkSoft)
                }
                if item.remindEveryDays > 0 && !item.isStreak {
                    Text("раз в \(everyText(item.remindEveryDays))")
                        .font(.caption)
                        .foregroundStyle(DS.inkSoft)
                }
            }
            Spacer(minLength: 0)
            Button {
                if item.isStreak { resetting = item; return }
                withAnimation(DS.Motion.tap) {
                    item.lastDate = .now
                    try? modelContext.save()
                    NotificationManager.shared.scheduleLastTime(item)
                    tick += 1
                }
            } label: {
                Text(item.isStreak ? "Сорвался" : "Сегодня")
                    .font(.system(.footnote, weight: .semibold))
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(DS.accent.opacity(0.16), in: Capsule())
                    .foregroundStyle(DS.accent)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Отметить, что сделано сегодня")
        }
        .card(padding: 14)
        .contentShape(Rectangle())
        .onTapGesture { editing = item }
        .contextMenu {
            Button("Изменить", systemImage: "pencil") { editing = item }
            Button("Удалить", systemImage: "trash", role: .destructive) {
                NotificationManager.shared.cancelLastTime(item)
                modelContext.delete(item)
                try? modelContext.save()
            }
        }
    }

    private func everyText(_ days: Int) -> String {
        switch days {
        case 7: return "неделю"
        case 14: return "2 недели"
        case 30: return "месяц"
        case 90: return "3 месяца"
        case 180: return "полгода"
        case 365: return "год"
        default: return "\(days) \(PetStore.plural(days, "день", "дня", "дней"))"
        }
    }
}

struct LastTimeForm: View {
    var item: LastTimeItem?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title: String
    @State private var icon: String
    @State private var date: Date
    @State private var every: Int
    @State private var streak: Bool

    private let everyOptions: [(Int, String)] = [(0, "Не напоминать"), (14, "2 недели"), (30, "Месяц"), (90, "3 месяца"), (180, "Полгода"), (365, "Год")]

    init(item: LastTimeItem?) {
        self.item = item
        _title = State(initialValue: item?.title ?? "")
        _icon = State(initialValue: item?.icon ?? "clock.arrow.circlepath")
        _date = State(initialValue: item?.lastDate ?? .now)
        _every = State(initialValue: item?.remindEveryDays ?? 0)
        _streak = State(initialValue: item?.isStreak ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Режим", selection: $streak.animation()) {
                        Text("Последний раз").tag(false)
                        Text("Дней без этого").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                if item == nil {
                    Section("Быстрый выбор") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: DS.s8) {
                                ForEach(streak ? LastTimeItem.streakPresets : LastTimeItem.presets, id: \.0) { preset in
                                    Button {
                                        title = preset.0
                                        icon = preset.1
                                    } label: {
                                        Label(preset.0, systemImage: preset.1)
                                            .font(.system(.footnote, weight: .medium))
                                            .padding(.horizontal, 12).padding(.vertical, 8)
                                            .background(title == preset.0 ? DS.lime : DS.accent.opacity(0.14), in: Capsule())
                                            .foregroundStyle(title == preset.0 ? DS.onLime : DS.ink)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                Section {
                    TextField("Что именно", text: $title)
                    DatePicker(streak ? "Считаю с" : "Последний раз", selection: $date, in: ...Date.now, displayedComponents: .date)
                }
                if !streak {
                    Section("Напомнить через") {
                        Picker("Напоминание", selection: $every) {
                            ForEach(everyOptions, id: \.0) { Text($0.1).tag($0.0) }
                        }
                        .pickerStyle(.menu)
                    }
                }
            }
            .glassForm()
            .navigationTitle(item == nil ? "Новое дело" : "Изменить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let clean = title.trimmingCharacters(in: .whitespaces)
        let target: LastTimeItem
        if let item {
            target = item
            target.title = clean
            target.icon = icon
            target.lastDate = date
            target.remindEveryDays = streak ? 0 : every
            target.isStreak = streak
        } else {
            target = LastTimeItem(title: clean, icon: icon, lastDate: date, remindEveryDays: streak ? 0 : every)
            target.isStreak = streak
            modelContext.insert(target)
        }
        try? modelContext.save()
        NotificationManager.shared.scheduleLastTime(target)
        dismiss()
    }
}
