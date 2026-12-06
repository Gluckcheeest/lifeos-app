import SwiftUI
import SwiftData

/// Стена достижений: монеты со свечением, по месяцам.
struct AchievementsView: View {
    @Query(sort: \Achievement.date, order: .reverse) private var items: [Achievement]
    @State private var editing: Achievement?
    @State private var isAdding = false

    private var groups: [(String, [Achievement])] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: items) { cal.dateInterval(of: .month, for: $0.date)?.start ?? $0.date }
        return dict.keys.sorted(by: >).map { key in
            (key.formatted(.dateTime.locale(DS.ru).month(.wide).year()).capitalized, dict[key] ?? [])
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Достижения", subtitle: "Твоя стена") {
                    CircleIconButton(systemImage: "plus") { isAdding = true }
                }
                hero
                if items.isEmpty {
                    EmptyHint(systemImage: "star", text: "Запиши первое достижение")
                } else {
                    ForEach(groups, id: \.0) { group in
                        SectionHeader(group.0, subtitle: "\(group.1.count)")
                        ForEach(group.1) { item in
                            Button { editing = item } label: { row(item) }.buttonStyle(PressStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { item in
            NavigationStack { AchievementEditView(item: item) }
        }
        .sheet(isPresented: $isAdding) {
            NavigationStack { AchievementEditView(item: nil) }
        }
    }

    private var hero: some View {
        let thisYear = items.filter { Calendar.current.isDate($0.date, equalTo: .now, toGranularity: .year) }.count
        return HStack(spacing: DS.s16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(items.count)").font(DS.display(56)).foregroundStyle(.white).contentTransition(.numericText(value: Double(items.count)))
                Text("всего").font(.subheadline).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(thisYear)").font(DS.number(28)).foregroundStyle(.white)
                Text("в этом году").font(.caption).foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(DS.s24)
        .frame(maxWidth: .infinity)
        .background(DS.accentGradient, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: DS.accent.opacity(0.35), radius: 20, y: 10)
    }

    private func row(_ item: Achievement) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: "star.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(DS.accentGradient, in: Circle())
                .shadow(color: DS.accent.opacity(0.4), radius: 8, y: 3)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink).multilineTextAlignment(.leading)
                if !item.details.isEmpty {
                    Text(item.details).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(2).multilineTextAlignment(.leading)
                }
                FlowLayout(spacing: 6) {
                    if !item.typeRaw.isEmpty { Chip(text: item.typeRaw, color: DS.accent) }
                    if let area = item.lifeArea { Chip(text: area.name, color: DS.green) }
                    Chip(text: item.date.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)), color: DS.gray)
                }
            }
            Spacer(minLength: 0)
        }
        .card()
    }
}

struct AchievementEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<LifeArea> { !$0.isArchived }, sort: \LifeArea.name) private var areas: [LifeArea]

    private let existing: Achievement?
    @State private var title = ""
    @State private var type = ""
    @State private var date = Date.now
    @State private var details = ""
    @State private var area: LifeArea?

    init(item: Achievement?) {
        existing = item
        _title = State(initialValue: item?.title ?? "")
        _type = State(initialValue: item?.typeRaw ?? "")
        _date = State(initialValue: item?.date ?? .now)
        _details = State(initialValue: item?.details ?? "")
        _area = State(initialValue: item?.lifeArea)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Что получилось?", text: $title, axis: .vertical).font(.system(.title3, weight: .semibold))
                    TextField("Описание", text: $details, axis: .vertical).lineLimit(2...8)
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    Text("ТИП").font(.system(.caption2, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    FlowLayout(spacing: 6) {
                        ForEach(Achievement.types, id: \.self) { t in
                            Button { withAnimation(DS.Motion.tap) { type = type == t ? "" : t } } label: {
                                Chip(text: t, color: DS.accent, filled: type == t)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    DatePicker("Дата", selection: $date, displayedComponents: .date).environment(\.locale, DS.ru)
                    Picker("Сфера жизни", selection: $area) {
                        Text("Не выбрана").tag(LifeArea?.none)
                        ForEach(areas) { a in Text(a.name).tag(LifeArea?.some(a)) }
                    }
                    .tint(DS.ink)
                }
                .card()

                if let existing {
                    Button(role: .destructive) {
                        modelContext.delete(existing)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        Text("Удалить").frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationTitle(existing == nil ? "Новое достижение" : "Достижение")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let item = existing ?? Achievement(title: title)
        item.title = title
        item.typeRaw = type
        item.date = date
        item.details = details
        item.lifeArea = area
        if existing == nil { modelContext.insert(item) }
        try? modelContext.save()
        dismiss()
    }
}
