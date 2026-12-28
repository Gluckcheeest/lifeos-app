import SwiftUI
import SwiftData
import Charts

extension PetKind: Identifiable {
    var id: String { rawValue }
}

struct PetListRoute: Hashable {
    let petID: UUID
    let kind: String
}

extension PetRecord {
    /// Когда запись требует внимания: запланированная дата или дата следующего раза.
    var dueDate: Date? {
        if !isDone { return date }
        return nextDate
    }

    var kindValue: PetKind { PetKind(rawValue: kind) ?? .note }

    /// Минуты от начала суток (для сортировки расписания).
    var minuteOfDay: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// Попадает ли пункт рутины на этот день.
    func occurs(on day: Date) -> Bool {
        let cal = Calendar.current
        let d0 = cal.startOfDay(for: day)
        let s0 = cal.startOfDay(for: date)
        switch repeatDays {
        case 1: return d0 >= s0
        case 7: return d0 >= s0 && cal.component(.weekday, from: day) == cal.component(.weekday, from: date)
        default: return d0 == s0
        }
    }
}

/// Кнопка «назад» в стиле раздела.
struct PetBackButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.ink)
                .frame(width: 40, height: 40)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 0.8))
        }
        .buttonStyle(PressStyle())
    }
}

/// Чипы выбора одного значения.
struct PetChoiceChips: View {
    let items: [String]
    let selection: String
    let onPick: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button { onPick(item) } label: { AuroraChip(text: item, active: selection == item) }
                    .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Список записей одного вида

struct PetRecordListView: View {
    let pet: Pet
    let kind: PetKind
    @Environment(\.modelContext) private var modelContext
    @Query private var records: [PetRecord]
    @State private var editing: PetRecord?
    @State private var adding = false

    init(pet: Pet, kind: PetKind) {
        self.pet = pet
        self.kind = kind
        let pid = pet.id
        let k = kind.rawValue
        _records = Query(filter: #Predicate<PetRecord> { $0.petID == pid && $0.kind == k }, sort: \PetRecord.date, order: .reverse)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                PetBackButton()
                ScreenHeader(title: kind.title, subtitle: pet.name) {
                    CircleIconButton(systemImage: "plus") { adding = true }
                }
                if kind == .weight { weightSection }
                if records.isEmpty {
                    EmptyHint(systemImage: kind.icon, text: "Пока пусто. Нажми «+», чтобы добавить запись.")
                } else if kind == .moment {
                    momentsGrid
                } else {
                    ForEach(Array(records.enumerated()), id: \.element.id) { i, r in
                        Button { editing = r } label: { PetRecordRow(record: r, index: i) }
                            .buttonStyle(PressStyle())
                            .contextMenu {
                                Button("Изменить") { editing = r }
                                Button("Удалить", role: .destructive) { delete(r) }
                            }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $adding) { NavigationStack { PetEditRouter(pet: pet, kind: kind, record: nil) } }
        .sheet(item: $editing) { r in NavigationStack { PetEditRouter(pet: pet, kind: kind, record: r) } }
    }

    private func delete(_ r: PetRecord) {
        NotificationManager.shared.cancelPetReminder(recordID: r.id)
        modelContext.delete(r)
        try? modelContext.save()
    }

    private var momentsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(records) { r in
                Button { editing = r } label: {
                    ZStack(alignment: .bottomLeading) {
                        if let d = r.photoData { CoverImage(data: d, height: 170) } else { Color.white.opacity(0.1).frame(height: 170) }
                        LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 2) {
                            if !r.title.isEmpty { Text(r.title).font(.system(.footnote, weight: .semibold)).lineLimit(2) }
                            Text(r.date.formatted(.dateTime.day().month(.abbreviated).locale(DS.ru))).font(.caption2).opacity(0.85)
                        }
                        .foregroundStyle(.white).padding(10)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .contextMenu { Button("Удалить", role: .destructive) { delete(r) } }
            }
        }
    }

    @ViewBuilder
    private var weightSection: some View {
        let points = records.sorted { $0.date < $1.date }
        if let last = points.last {
            let delta = points.count > 1 ? last.value - points[points.count - 2].value : 0
            let sub = points.count > 1 ? String(format: "%+.2f кг с прошлого раза", delta) : "Первая запись"
            HStack(spacing: DS.s16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("СЕЙЧАС").font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                    Text(String(format: "%.2f кг", last.value)).font(DS.number(34))
                    Text(sub).font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(DS.s16)
            .glowTile(.pets, tl: 32, tr: 32, br: 32, bl: 14)
        }
        if points.count >= 2 {
            PetWeightChart(points: points)
        }
    }
}

/// График веса: можно вести пальцем по датам.
struct PetWeightChart: View {
    let points: [PetRecord]
    @State private var selectedDate: Date?

    private var picked: PetRecord? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(label).font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft)
            Chart {
                ForEach(points) { r in
                    LineMark(x: .value("Дата", r.date), y: .value("кг", r.value))
                        .foregroundStyle(DS.accent)
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Дата", r.date), y: .value("кг", r.value))
                        .foregroundStyle(DS.accent)
                }
                if let p = picked {
                    RuleMark(x: .value("Дата", p.date)).foregroundStyle(DS.ink.opacity(0.25))
                    PointMark(x: .value("Дата", p.date), y: .value("кг", p.value))
                        .symbolSize(120).foregroundStyle(DS.lime)
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 170)
        }
        .padding(DS.s16)
        .background(GlassSurface())
        .sensoryFeedback(.selection, trigger: picked?.id)
    }

    private var label: String {
        guard let p = picked else { return "Веди пальцем по графику" }
        return String(format: "%.2f кг", p.value) + " · " + p.date.formatted(.dateTime.locale(DS.ru).day().month(.wide).year())
    }
}

struct PetRecordRow: View {
    let record: PetRecord
    var index = 0

    private var kind: PetKind { record.kindValue }

    private var title: String {
        if kind == .weight { return String(format: "%.2f %@", record.value, record.unit.isEmpty ? "кг" : record.unit) }
        if kind == .measure { return record.title + " · " + String(format: "%g", record.value) + " см" }
        return record.title.isEmpty ? kind.single : record.title
    }

    private var detail: String {
        var parts: [String] = []
        if !record.category.isEmpty { parts.append(record.category) }
        if kind == .reminder {
            parts.append(PetCatalog.intervalText(record.repeatDays))
            if record.importance > 0 { parts.append(PetCatalog.importanceTitles[min(record.importance, 2)].lowercased()) }
        }
        if kind == .medication && record.isScheduledCourse { parts.append(record.tags.sorted().joined(separator: ", ")) }
        if !record.subtitle.isEmpty { parts.append(record.subtitle) }
        if kind == .visit && !record.doctor.isEmpty { parts.append(record.doctor) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: kind.icon).font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .glowTile(.pets, tl: 16, tr: 10, br: 16, bl: 16)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(2)
                if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(2) }
                Text(record.date.formatted(.dateTime.day().month(.wide).year().locale(DS.ru)))
                    .font(.caption).foregroundStyle(DS.inkSoft)
                if let due = record.dueDate { dueLabel(due) }
            }
            Spacer(minLength: 0)
            if !record.isDone { Image(systemName: "clock").foregroundStyle(DS.accent) }
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .appear(index)
    }

    private func dueLabel(_ due: Date) -> some View {
        let overdue = due < Calendar.current.startOfDay(for: .now)
        let text = (record.isDone ? "Следующий раз: " : "План: ") + due.formatted(.dateTime.day().month(.abbreviated).locale(DS.ru))
        return Text(overdue ? "Просрочено · " + text : text)
            .font(.system(.caption, weight: .semibold))
            .foregroundStyle(overdue ? DS.red : DS.green)
    }
}

// MARK: - Форма записи

struct PetRecordEditView: View {
    let pet: Pet
    let kind: PetKind
    let record: PetRecord?
    var preset: String? = nil
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var repeatDays = 0
    @State private var date = Date.now
    @State private var title = ""
    @State private var category = ""
    @State private var subtitle = ""
    @State private var valueText = ""
    @State private var costText = ""
    @State private var extra = ""
    @State private var notes = ""
    @State private var isDone = true
    @State private var hasNext = false
    @State private var nextDate = Date.now
    @State private var autoNext = true
    @State private var duration = 30
    @State private var photo: Data?
    @State private var autoMark = false
    @State private var routineLead = 0
    @State private var loaded = false

    private var cfg: PetFormConfig { kind.form }

    private var valueTitle: String {
        if kind == .routine { return category == "Прогулка" ? "Длительность" : "Порция" }
        return cfg.valueLabel
    }

    private var valueUnit: String {
        if kind == .routine { return category == "Прогулка" ? "мин" : "г" }
        return cfg.unit
    }

    private var canSave: Bool {
        if kind == .weight { return parsedValue > 0 }
        if kind == .measure && parsedValue <= 0 { return false }
        return !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static let costKinds: Set<PetKind> = [.vaccine, .parasite, .visit, .medication, .surgery, .care, .food, .document]

    private var parsedCost: Double {
        Double(costText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var parsedValue: Double {
        Double(valueText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var suggestionItems: [String] {
        if kind == .parasite { return PetCatalog.drugs(for: category).map(\.0) }
        return cfg.suggestions
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .pets, icon: kind.icon, caption: pet.name, title: record == nil ? "Новая запись: " + kind.single : kind.single)
                FieldCard(title: "Дата") { DatePicker("Когда", selection: $date, displayedComponents: [.date, .hourAndMinute]).labelsHidden() }
                if cfg.fixedTitle == nil { titleCard }
                if !cfg.categories.isEmpty { categoryCard }
                if !cfg.valueLabel.isEmpty { valueCard }
                if !cfg.subtitleLabel.isEmpty {
                    FieldCard(title: cfg.subtitleLabel) { TextField(cfg.subtitlePlaceholder, text: $subtitle) }
                }
                if !cfg.extraLabel.isEmpty {
                    FieldCard(title: cfg.extraLabel) { TextField(cfg.extraPlaceholder, text: $extra) }
                }
                if Self.costKinds.contains(kind) {
                    FieldCard(title: "Стоимость") {
                        HStack {
                            TextField("0", text: $costText).keyboardType(.decimalPad).font(DS.number(24))
                            Image(systemName: "banknote").foregroundStyle(DS.inkSoft)
                        }
                        Text("Необязательно. Попадёт в расходы на питомца.").font(.caption).foregroundStyle(DS.inkSoft)
                    }
                }
                if !cfg.repeatOptions.isEmpty { repeatCard }
                if kind == .routine { routineExtraCard }
                if cfg.hasDone || cfg.hasNext || cfg.hasDuration { planCard }
                FieldCard(title: cfg.notesLabel) { TextField("Необязательно", text: $notes, axis: .vertical).lineLimit(2...6) }
                if cfg.hasPhoto { photoCard }
                if let record {
                    Button(role: .destructive) { delete(record) } label: {
                        Label("Удалить запись", systemImage: "trash").frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Сохранить") { save() }.disabled(!canSave) }
        }
        .onAppear(perform: load)
        .onChange(of: date) { _, _ in recomputeNext() }
        .onChange(of: duration) { _, _ in recomputeNext() }
    }

    // MARK: Блоки формы

    private var titleCard: some View {
        FieldCard(title: cfg.titleLabel) {
            TextField(cfg.titlePlaceholder, text: $title).font(.system(.body, weight: .medium))
            if !suggestionItems.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestionItems, id: \.self) { s in
                            Button { pickSuggestion(s) } label: { AuroraChip(text: s, active: title == s) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var categoryCard: some View {
        FieldCard(title: cfg.categoryLabel) {
            PetChoiceChips(items: cfg.categories, selection: category) { picked in
                category = category == picked ? "" : picked
            }
        }
    }

    private var valueCard: some View {
        FieldCard(title: valueTitle) {
            HStack {
                TextField("0.0", text: $valueText).keyboardType(.decimalPad).font(DS.number(28))
                Text(valueUnit).foregroundStyle(DS.inkSoft)
            }
        }
    }

    private var repeatCard: some View {
        FieldCard(title: "Повтор") {
            FlowLayout(spacing: 8) {
                ForEach(cfg.repeatOptions, id: \.1) { opt in
                    Button { repeatDays = opt.1 } label: { AuroraChip(text: opt.0, active: repeatDays == opt.1) }.buttonStyle(.plain)
                }
            }
        }
    }

    private var routineExtraCard: some View {
        FieldCard(title: "Напоминание и отметка") {
            Toggle("Отмечать автоматически", isOn: $autoMark)
            Text("Когда время наступит, пункт отметится сам. Снять отметку можно вручную.").font(.caption).foregroundStyle(DS.inkSoft)
            Text("Напомнить").font(.footnote).foregroundStyle(DS.inkSoft)
            FlowLayout(spacing: 8) {
                ForEach([("Вовремя", 0), ("За 10 мин", 10), ("За 30 мин", 30), ("За 1 час", 60)], id: \.1) { opt in
                    Button { routineLead = opt.1 } label: { AuroraChip(text: opt.0, active: routineLead == opt.1) }.buttonStyle(.plain)
                }
            }
        }
    }

    private var planCard: some View {
        FieldCard(title: "План") {
            if cfg.hasDone { Toggle(cfg.doneLabel, isOn: $isDone.animation()) }
            if cfg.hasDuration {
                Stepper("Действует \(duration) дн.", value: $duration, in: 1...730, step: 1)
            }
            if cfg.hasNext {
                Toggle("Запланировать: " + cfg.nextLabel.lowercased(), isOn: $hasNext.animation())
                if hasNext {
                    DatePicker(cfg.nextLabel, selection: Binding(get: { nextDate }, set: { nextDate = $0; autoNext = false }), displayedComponents: .date)
                }
            }
        }
    }

    private var photoCard: some View {
        FieldCard(title: "Фото или документ") {
            if let photo { CoverImage(data: photo, height: 140).clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous)) }
            PhotoSourceRow(data: $photo)
            if photo != nil { Button("Убрать фото", role: .destructive) { photo = nil }.font(.footnote) }
        }
    }

    // MARK: Логика

    private func pickSuggestion(_ s: String) {
        title = s
        if kind == .parasite, let d = PetCatalog.drugs(for: category).first(where: { $0.0 == s })?.1 { duration = d }
    }

    private func recomputeNext() {
        guard autoNext, cfg.hasNext else { return }
        let days = kind == .parasite ? duration : cfg.nextDefaultDays
        if days > 0 { nextDate = Calendar.current.date(byAdding: .day, value: days, to: date) ?? date }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let r = record {
            date = r.date; title = r.title; category = r.category; subtitle = r.subtitle
            valueText = r.value == 0 ? "" : String(format: "%g", r.value)
            costText = r.cost == 0 ? "" : String(format: "%g", r.cost)
            extra = r.extra; notes = r.notes; isDone = r.isDone; photo = r.photoData; repeatDays = r.repeatDays
            autoMark = r.tags.contains(PetCareLogic.autoTag); routineLead = max(r.leadMinutes, 0)
            if r.durationDays > 0 { duration = r.durationDays }
            if let n = r.nextDate { hasNext = true; nextDate = n; autoNext = false }
        } else {
            if kind == .parasite { category = PetCatalog.parasiteCategories[0] }
            if kind == .routine {
                if preset == "feed" {
                    category = "Еда"; repeatDays = 1; autoMark = true
                } else if preset == "walk" {
                    category = "Прогулка"; repeatDays = 1; autoMark = true
                } else if let preset {
                    category = preset; title = preset; repeatDays = 0
                } else {
                    repeatDays = 1
                }
            } else if let preset {
                category = preset
            }
            if cfg.hasNext && kind != .visit && kind != .medication { hasNext = true }
            if kind == .visit { isDone = true }
            recomputeNext()
        }
    }

    private func save() {
        let r = record ?? PetRecord(petID: pet.id, kind: kind.rawValue)
        r.date = date
        r.title = cfg.fixedTitle ?? title.trimmingCharacters(in: .whitespaces)
        r.category = category
        r.subtitle = subtitle
        r.extra = extra
        r.notes = notes
        r.value = parsedValue
        r.cost = Self.costKinds.contains(kind) ? parsedCost : 0
        r.unit = valueUnit
        if kind == .routine {
            r.tags = autoMark ? [PetCareLogic.autoTag] : []
            r.leadMinutes = routineLead
        }
        r.isDone = cfg.hasDone ? isDone : true
        r.durationDays = cfg.hasDuration ? duration : 0
        r.repeatDays = repeatDays
        r.nextDate = (cfg.hasNext && hasNext) ? nextDate : nil
        r.photoData = photo
        if record == nil {
            modelContext.insert(r)
            supersedeOlder(than: r)
        }
        try? modelContext.save()
        if kind == .routine { scheduleRoutine(r) } else { scheduleReminder(for: r) }
        FlightCenter.shared.fire(kind.single + " сохранён" + (kind == .vaccine || kind == .parasite ? "а" : ""), icon: kind.icon)
        dismiss()
    }

    /// Новая запись «закрывает» предыдущие напоминания с тем же названием.
    private func supersedeOlder(than new: PetRecord) {
        guard new.isDone, cfg.hasNext else { return }
        let pid = pet.id
        let k = kind.rawValue
        let name = new.title
        let all = (try? modelContext.fetch(FetchDescriptor<PetRecord>(predicate: #Predicate<PetRecord> { $0.petID == pid && $0.kind == k }))) ?? []
        for old in all where old.id != new.id && old.title == name && old.nextDate != nil && old.date <= new.date {
            old.nextDate = nil
            NotificationManager.shared.cancelPetReminder(recordID: old.id)
        }
    }

    private func scheduleReminder(for r: PetRecord) {
        guard let due = r.dueDate else {
            NotificationManager.shared.cancelPetReminder(recordID: r.id)
            return
        }
        let label = r.title.isEmpty ? kind.single : r.title
        NotificationManager.shared.requestAuthorizationIfNeeded()
        NotificationManager.shared.schedulePetReminder(recordID: r.id, petName: pet.name, title: label, date: due)
    }

    private func scheduleRoutine(_ r: PetRecord) {
        NotificationManager.shared.requestAuthorizationIfNeeded()
        NotificationManager.shared.schedulePetRoutine(recordID: r.id, petName: pet.name, title: r.title, time: r.date, repeatDays: r.repeatDays, leadMinutes: r.leadMinutes)
    }

    private func delete(_ r: PetRecord) {
        NotificationManager.shared.cancelPetReminder(recordID: r.id)
        modelContext.delete(r)
        try? modelContext.save()
        dismiss()
    }
}
