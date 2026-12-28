import SwiftUI
import SwiftData

/// «Отсчёты»: сколько дней до Нового года, отпуска или любого своего события.
struct CountdownsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CountdownItem.date) private var items: [CountdownItem]
    @State private var showAdd = false
    @State private var editing: CountdownItem?

    private var upcoming: [CountdownItem] { items.filter { !$0.isPast } }
    private var past: [CountdownItem] { items.filter(\.isPast).reversed() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Отсчёты", subtitle: items.isEmpty ? "До важных дат" : "\(upcoming.count) впереди") {
                    CircleIconButton(systemImage: "plus") { showAdd = true }
                }
                if let next = upcoming.first {
                    AuroraHero(
                        gamma: .trips,
                        caption: "Ближайшее",
                        value: next.daysLeft == 0 ? "Сегодня" : "\(next.daysLeft) \(PetStore.plural(next.daysLeft, "день", "дня", "дней"))",
                        subtitle: next.title,
                        icon: next.icon
                    )
                    .appear(0)
                }
                if items.isEmpty {
                    EmptyHint(systemImage: "hourglass", text: "Добавь Новый год, отпуск или концерт — и увидишь, сколько осталось.").card()
                }
                ForEach(upcoming) { row($0) }
                if !past.isEmpty {
                    SectionHeader("Уже прошло")
                    ForEach(past) { row($0) }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) { CountdownForm(item: nil) }
        .sheet(item: $editing) { CountdownForm(item: $0) }
    }

    private func row(_ item: CountdownItem) -> some View {
        HStack(spacing: 14) {
            Image(systemName: item.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(item.isPast ? DS.inkSoft : DS.accent)
                .frame(width: 44, height: 44)
                .background(DS.surfaceHigh, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.headline).foregroundStyle(DS.ink).lineLimit(1)
                Text(item.date.formatted(.dateTime.locale(DS.ru).day().month(.wide).year())).font(.footnote).foregroundStyle(DS.inkSoft)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(abs(item.daysLeft))").font(DS.number(26)).foregroundStyle(item.isPast ? DS.inkSoft : DS.ink)
                Text(item.isPast ? "дн. назад" : "дн.").font(.caption2).foregroundStyle(DS.inkSoft)
            }
        }
        .card(padding: 14)
        .contentShape(Rectangle())
        .onTapGesture { editing = item }
        .contextMenu {
            Button("Изменить", systemImage: "pencil") { editing = item }
            Button("Удалить", systemImage: "trash", role: .destructive) {
                modelContext.delete(item)
                try? modelContext.save()
            }
        }
    }
}

struct CountdownForm: View {
    var item: CountdownItem?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title: String
    @State private var icon: String
    @State private var date: Date

    init(item: CountdownItem?) {
        self.item = item
        _title = State(initialValue: item?.title ?? "")
        _icon = State(initialValue: item?.icon ?? "calendar")
        _date = State(initialValue: item?.date ?? Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                if item == nil {
                    Section("Быстрый выбор") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: DS.s8) {
                                ForEach(CountdownItem.presets, id: \.0) { preset in
                                    Button { pick(preset) } label: {
                                        Label(preset.0, systemImage: preset.1)
                                            .font(.system(.footnote, weight: .medium))
                                            .padding(.horizontal, 12).padding(.vertical, 8)
                                            .background(title == preset.0 ? DS.ink : DS.surfaceHigh, in: Capsule())
                                            .foregroundStyle(title == preset.0 ? DS.bg : DS.ink)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                Section {
                    TextField("Событие", text: $title)
                    DatePicker("Дата", selection: $date, displayedComponents: .date)
                }
            }
            .glassForm()
            .navigationTitle(item == nil ? "Новый отсчёт" : "Изменить")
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

    private func pick(_ preset: (String, String)) {
        title = preset.0
        icon = preset.1
        let cal = Calendar.current
        if preset.0 == "Новый год" {
            let year = cal.component(.year, from: .now) + 1
            date = cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? date
        }
    }

    private func save() {
        let clean = title.trimmingCharacters(in: .whitespaces)
        if let item {
            item.title = clean; item.icon = icon; item.date = date
        } else {
            modelContext.insert(CountdownItem(title: clean, icon: icon, date: date))
        }
        try? modelContext.save()
        dismiss()
    }
}
