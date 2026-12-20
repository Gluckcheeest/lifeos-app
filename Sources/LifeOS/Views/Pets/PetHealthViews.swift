import SwiftUI
import SwiftData

// MARK: - Помощники

enum PetClock {
    static func hm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    static func date(_ hm: String, on day: Date = Date.now) -> Date {
        let p = hm.split(separator: ":").compactMap { Int($0) }
        let h = p.count == 2 ? p[0] : 9
        let m = p.count == 2 ? p[1] : 0
        return Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: day) ?? day
    }

    static func short(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.abbreviated).locale(DS.ru))
    }

    static func long(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.wide).locale(DS.ru))
    }

    /// Завтра 09:00, если сегодня уже позже девяти, иначе сегодня 09:00.
    static func defaultDue() -> Date {
        let now = Date.now
        let today9 = date("09:00", on: now)
        if today9 > now { return today9 }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        return date("09:00", on: tomorrow)
    }
}

struct PetPresetBox: Identifiable {
    let id = UUID()
    let value: String
}

extension PetRecord {
    var direction: PetCatalog.Direction? { PetCatalog.Direction(rawValue: category) }

    // Курс лекарств
    var isScheduledCourse: Bool { !tags.isEmpty }
    var courseStart: Date { Calendar.current.startOfDay(for: date) }

    var courseEnd: Date? {
        guard durationDays > 0 else { return nil }
        return Calendar.current.date(byAdding: .day, value: durationDays - 1, to: courseStart)
    }

    func courseOccurs(on day: Date) -> Bool {
        let cal = Calendar.current
        let d = cal.startOfDay(for: day)
        guard isScheduledCourse, d >= courseStart else { return false }
        if let end = courseEnd, d > end { return false }
        let gap = cal.dateComponents([.day], from: courseStart, to: d).day ?? 0
        return repeatDays <= 1 || gap % repeatDays == 0
    }

    var courseIsActive: Bool {
        if let end = courseEnd { return end >= Calendar.current.startOfDay(for: Date.now) }
        return true
    }

    var courseDayNumber: Int {
        let gap = Calendar.current.dateComponents([.day], from: courseStart, to: Calendar.current.startOfDay(for: Date.now)).day ?? 0
        return max(gap + 1, 1)
    }
}

enum PetReminderActions {
    @MainActor
    static func schedule(_ r: PetRecord, pet: Pet) {
        NotificationManager.shared.requestAuthorizationIfNeeded()
        NotificationManager.shared.schedulePetReminder(recordID: r.id, petName: pet.name, title: r.title, date: r.nextDate, importance: r.importance, leadMinutes: r.leadMinutes)
    }

    /// Отметка «сделано»: пишет в журнал и переносит напоминание на следующий срок.
    @MainActor
    static func complete(_ r: PetRecord, pet: Pet, context: ModelContext) {
        let cal = Calendar.current
        let log = PetRecord(petID: pet.id, kind: PetKind.reminderLog.rawValue, date: Date.now)
        log.title = r.title
        log.category = r.category
        log.extra = r.id.uuidString
        context.insert(log)
        let old = r.nextDate ?? Date.now
        let hm = cal.dateComponents([.hour, .minute], from: old)
        r.date = Date.now
        if r.repeatDays > 0, let next = cal.date(byAdding: .day, value: r.repeatDays, to: Date.now) {
            r.nextDate = cal.date(bySettingHour: hm.hour ?? 9, minute: hm.minute ?? 0, second: 0, of: next) ?? next
        } else {
            r.nextDate = nil
        }
        try? context.save()
        schedule(r, pet: pet)
        FlightCenter.shared.fire(r.title + ": готово", icon: "checkmark")
    }
}

/// Выбирает нужный редактор для вида записи.
struct PetEditRouter: View {
    let pet: Pet
    let kind: PetKind
    let record: PetRecord?
    var preset: String? = nil

    var body: some View {
        switch kind {
        case .reminder: PetReminderEditView(pet: pet, record: record, preset: preset)
        case .visit: PetVisitEditView(pet: pet, record: record, preset: preset)
        case .medication: PetCourseEditView(pet: pet, record: record)
        default: PetRecordEditView(pet: pet, kind: kind, record: record, preset: preset)
        }
    }
}

// MARK: - Вкладка «Здоровье»

struct PetHealthTab: View {
    let pet: Pet
    let records: [PetRecord]
    let onAdd: (PetKind, String?) -> Void
    let onEdit: (PetRecord) -> Void
    @State private var mode = 0
    @State private var direction: PetCatalog.Direction?

    private func list(_ k: PetKind) -> [PetRecord] { records.filter { $0.kind == k.rawValue } }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            AuroraSegmented(selection: $mode, items: [(0, "Обзор"), (1, "Лечение")])
            if mode == 0 {
                overview
            } else {
                PetTreatmentView(pet: pet, records: records, onAdd: onAdd, onEdit: onEdit)
            }
        }
        .sheet(item: $direction) { d in
            PetDirectionSheet(pet: pet, direction: d, records: records)
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            sectionTitle("МЕДКАРТА")
            weightCard
            visitsCard
            HStack {
                sectionTitle("НАПРАВЛЕНИЯ УХОДА")
                Spacer()
                NavigationLink(value: PetListRoute(petID: pet.id, kind: PetKind.reminder.rawValue)) {
                    Text("Все напоминания").font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.accent)
                }
            }
            directionsGrid
            sectionTitle("ЖУРНАЛ")
            journalGrid
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
    }

    // MARK: Медкарта

    private var weightCard: some View {
        let last = list(.weight).first
        let value = last.map { String(format: "%.2f кг", $0.value) } ?? "Не указан"
        let hint = last.map { "Обновлено " + PetClock.short($0.date) } ?? "Для расчёта корма и доз"
        return NavigationLink(value: PetListRoute(petID: pet.id, kind: PetKind.weight.rawValue)) {
            medCard(icon: PetKind.weight.icon, label: "ВЕС", value: value, hint: hint, action: last == nil ? "Указать" : "Добавить", gamma: .pets) {
                onAdd(.weight, nil)
            }
        }
        .buttonStyle(PressStyle())
    }

    private var visitsCard: some View {
        let visits = list(.visit)
        let planned = visits.filter { !$0.isDone }.sorted { $0.date < $1.date }.first
        let last = visits.first { $0.isDone }
        var value = "Нет записей"
        var hint = "Для истории осмотров и документов"
        if let planned {
            value = "Ближайший: " + PetClock.short(planned.date)
            hint = planned.title
        } else if let last {
            value = "Последний: " + PetClock.short(last.date)
            hint = last.title
        }
        return NavigationLink(value: PetListRoute(petID: pet.id, kind: PetKind.visit.rawValue)) {
            medCard(icon: PetKind.visit.icon, label: "ВИЗИТЫ", value: value, hint: hint, action: "Добавить", gamma: .goals) {
                onAdd(.visit, nil)
            }
        }
        .buttonStyle(PressStyle())
    }

    private func medCard(icon: String, label: String, value: String, hint: String, action: String, gamma: Gamma, onTap: @escaping () -> Void) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold))
                .frame(width: 46, height: 46)
                .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                Text(value).font(.system(.headline, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(hint).font(.caption).opacity(0.85).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button(action: onTap) {
                Text(action).font(.system(.footnote, weight: .bold))
                    .foregroundStyle(DS.onLime)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(DS.lime, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .foregroundStyle(.white)
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(gamma, tl: 26, tr: 14, br: 26, bl: 26)
    }

    // MARK: Направления

    private func gamma(for d: PetCatalog.Direction) -> Gamma {
        switch d {
        case .hygiene: return .trips
        case .prophylaxis: return .energy
        case .vetcheck: return .goals
        case .vaccines: return .ideas
        }
    }

    private func reminders(in d: PetCatalog.Direction) -> [PetRecord] {
        list(.reminder).filter { $0.category == d.rawValue }
    }

    private var directionsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
            ForEach(Array(PetCatalog.Direction.allCases.enumerated()), id: \.element) { i, d in
                Button { direction = d } label: { directionTile(d, index: i) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    private func directionTile(_ d: PetCatalog.Direction, index: Int) -> some View {
        let items = reminders(in: d)
        let next = items.compactMap { $0.nextDate }.min()
        let overdue = (next ?? .distantFuture) < Calendar.current.startOfDay(for: Date.now)
        var status = "Не добавлено"
        var extra = "+ Добавить"
        if !items.isEmpty {
            status = "\(items.count) \(PetStore.plural(items.count, "напоминание", "напоминания", "напоминаний"))"
            extra = next.map { (overdue ? "Просрочено · " : "Дальше: ") + PetClock.short($0) } ?? "Без даты"
        }
        return VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                Image(systemName: d.icon).font(.system(size: 18, weight: .semibold))
                    .frame(width: 38, height: 38)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).opacity(0.7)
            }
            Text(d.rawValue).font(.system(.headline, weight: .bold))
            Text(status).font(.caption).opacity(0.9)
            Text(extra).font(.system(.caption, weight: .bold)).opacity(overdue ? 1 : 0.95)
        }
        .foregroundStyle(.white)
        .padding(DS.s12)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .glowTile(gamma(for: d), tl: index % 2 == 0 ? 28 : 16, tr: index % 2 == 0 ? 16 : 28, br: 24, bl: 24)
        .appear(index)
    }

    // MARK: Журнал

    private let journalKinds: [PetKind] = [.vaccine, .parasite, .illness, .surgery, .symptom, .measure, .chip, .vet, .document]

    private var journalGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s8), GridItem(.flexible(), spacing: DS.s8)], spacing: DS.s8) {
            ForEach(journalKinds) { k in
                NavigationLink(value: PetListRoute(petID: pet.id, kind: k.rawValue)) { journalTile(k) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    private func journalTile(_ k: PetKind) -> some View {
        let n = list(k).count
        return HStack(spacing: 10) {
            Image(systemName: k.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.accent)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(k.title).font(.system(.footnote, weight: .bold)).foregroundStyle(DS.ink).lineLimit(1)
                Text(n == 0 ? "Нет записей" : "\(n)").font(.caption2).foregroundStyle(DS.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface(radius: DS.rM))
    }
}

// MARK: - Направление ухода: список и шаблоны

struct PetDirectionSheet: View {
    let pet: Pet
    let direction: PetCatalog.Direction
    let records: [PetRecord]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var editing: PetRecord?
    @State private var adding: PetPresetBox?

    private var items: [PetRecord] {
        records.filter { $0.kind == PetKind.reminder.rawValue && $0.category == direction.rawValue }
            .sorted { ($0.nextDate ?? .distantFuture) < ($1.nextDate ?? .distantFuture) }
    }

    private var journalKind: PetKind? {
        switch direction {
        case .vaccines: return .vaccine
        case .prophylaxis: return .parasite
        case .vetcheck: return .visit
        case .hygiene: return nil
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    HStack {
                        Text(direction.rawValue).font(DS.title(30))
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(DS.ink)
                                .frame(width: 36, height: 36).background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(PressStyle())
                    }
                    if !items.isEmpty { activeSection }
                    templatesSection
                    PillButton(title: "Своё напоминание", systemImage: "plus", prominent: true) {
                        adding = PetPresetBox(value: direction.rawValue + "||0")
                    }
                    if let k = journalKind { journalLink(k) }
                }
                .padding(.horizontal, DS.s16)
                .padding(.top, DS.s16)
                .padding(.bottom, 40)
            }
            .warmScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
        .sheet(item: $editing) { r in
            NavigationStack { PetReminderEditView(pet: pet, record: r, preset: nil) }
        }
        .sheet(item: $adding) { box in
            NavigationStack { PetReminderEditView(pet: pet, record: nil, preset: box.value) }
        }
    }

    private var activeSection: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text("АКТИВНЫЕ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            ForEach(items) { r in activeRow(r) }
        }
    }

    private func activeRow(_ r: PetRecord) -> some View {
        let due = r.nextDate
        let overdue = (due ?? .distantFuture) < Calendar.current.startOfDay(for: Date.now)
        var sub = PetCatalog.intervalText(r.repeatDays)
        if let due { sub += " · " + (overdue ? "просрочено, " : "дальше ") + PetClock.short(due) }
        return HStack(spacing: DS.s12) {
            Button { editing = r } label: {
                HStack(spacing: DS.s12) {
                    Image(systemName: direction.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .glowTile(.pets, tl: 14, tr: 10, br: 14, bl: 14)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(r.title).font(.system(.subheadline, weight: .bold)).foregroundStyle(DS.ink).lineLimit(1)
                            if r.importance > 0 {
                                Image(systemName: r.importance > 1 ? "exclamationmark.2" : "exclamationmark")
                                    .font(.system(size: 11, weight: .bold)).foregroundStyle(r.importance > 1 ? DS.red : DS.yellow)
                            }
                        }
                        Text(sub).font(.caption).foregroundStyle(overdue ? DS.red : DS.inkSoft).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            Button { PetReminderActions.complete(r, pet: pet, context: modelContext) } label: {
                Text("Сделано").font(.system(.footnote, weight: .bold)).foregroundStyle(DS.onLime)
                    .padding(.horizontal, 12).padding(.vertical, 8).background(DS.lime, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
    }

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text("ГОТОВЫЕ ЗАДАЧИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            ForEach(direction.templates, id: \.self) { t in templateRow(t) }
        }
    }

    private func templateRow(_ t: PetCatalog.CareTemplate) -> some View {
        let added = items.contains { $0.title == t.title }
        return Button {
            adding = PetPresetBox(value: "\(direction.rawValue)|\(t.title)|\(t.days)")
        } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: direction.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.accent)
                    .frame(width: 40, height: 40)
                    .background(DS.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(.system(.subheadline, weight: .bold)).foregroundStyle(DS.ink).multilineTextAlignment(.leading)
                    Text(PetCatalog.intervalText(t.days)).font(.caption).foregroundStyle(DS.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                    .font(.system(size: 22)).foregroundStyle(added ? DS.green : DS.inkSoft)
            }
            .padding(DS.s12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassSurface())
        }
        .buttonStyle(PressStyle())
    }

    private func journalLink(_ k: PetKind) -> some View {
        NavigationLink {
            PetRecordListView(pet: pet, kind: k).warmScreen()
        } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: k.icon).foregroundStyle(DS.accent)
                Text("Журнал: " + k.title.lowercased()).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(DS.inkSoft)
            }
            .padding(DS.s12)
            .background(GlassSurface())
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Напоминание ухода

struct PetReminderEditView: View {
    let pet: Pet
    let record: PetRecord?
    var preset: String? = nil
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var direction = PetCatalog.Direction.hygiene.rawValue
    @State private var importance = 0
    @State private var due = PetClock.defaultDue()
    @State private var repeatDays = 0
    @State private var lead = 1440
    @State private var notes = ""
    @State private var showHint = false
    @State private var loaded = false

    private var dir: PetCatalog.Direction { PetCatalog.Direction(rawValue: direction) ?? .hygiene }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .pets, icon: dir.icon, caption: pet.name, title: record == nil ? "Новое напоминание" : "Напоминание")
                nameCard
                FieldCard(title: "Направление") {
                    PetChoiceChips(items: PetCatalog.Direction.allCases.map(\.rawValue), selection: direction) { direction = $0 }
                }
                importanceCard
                scheduleCard
                FieldCard(title: "Заметка") {
                    TextField("Например, половина таблетки после еды", text: $notes, axis: .vertical).lineLimit(2...5)
                }
                if let record {
                    Button(role: .destructive) { delete(record) } label: {
                        Label("Удалить напоминание", systemImage: "trash").frame(maxWidth: .infinity).padding(.vertical, 12)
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
    }

    private var nameCard: some View {
        FieldCard(title: "Название") {
            TextField("Что нужно сделать", text: $title).font(.system(.body, weight: .medium))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(dir.templates, id: \.self) { t in
                        Button { title = t.title; repeatDays = t.days } label: { AuroraChip(text: t.title, active: title == t.title) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var importanceCard: some View {
        FieldCard(title: "Насколько важно") {
            AuroraSegmented(selection: $importance, items: [(0, "Обычное"), (1, "Важное"), (2, "Критичное")])
            Button { withAnimation(DS.Motion.tap) { showHint.toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: importance == 0 ? "bell" : "bell.badge")
                    Text(importance == 0 ? "Одно обычное напоминание" : (importance == 1 ? "Напомним несколько раз" : "Напомним настойчиво"))
                        .font(.system(.footnote, weight: .semibold))
                    Spacer()
                    Image(systemName: showHint ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(DS.accent)
            }
            .buttonStyle(.plain)
            if showHint {
                Text(PetCatalog.importanceHints[min(importance, 2)]).font(.footnote).foregroundStyle(DS.inkSoft)
            }
        }
    }

    private var scheduleCard: some View {
        FieldCard(title: "Расписание") {
            DatePicker("Следующее", selection: $due, displayedComponents: [.date, .hourAndMinute])
            Text("Повторять").font(.footnote).foregroundStyle(DS.inkSoft)
            FlowLayout(spacing: 8) {
                ForEach(PetCatalog.repeatChoices, id: \.1) { opt in
                    Button { repeatDays = opt.1 } label: { AuroraChip(text: opt.0, active: repeatDays == opt.1) }.buttonStyle(.plain)
                }
            }
            if repeatDays > 0 {
                Stepper("Каждые \(repeatDays) дн.", value: $repeatDays, in: 1...730)
            }
            Text("Предупредить заранее").font(.footnote).foregroundStyle(DS.inkSoft)
            FlowLayout(spacing: 8) {
                ForEach(PetCatalog.leadChoices, id: \.1) { opt in
                    Button { lead = opt.1 } label: { AuroraChip(text: opt.0, active: lead == opt.1) }.buttonStyle(.plain)
                }
            }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let r = record {
            title = r.title; direction = r.category.isEmpty ? direction : r.category
            importance = r.importance; due = r.nextDate ?? due
            repeatDays = r.repeatDays; lead = r.leadMinutes; notes = r.notes
        } else if let preset {
            let parts = preset.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            if parts.count == 3 {
                direction = parts[0]; title = parts[1]; repeatDays = Int(parts[2]) ?? 0
            }
        }
    }

    private func save() {
        let r = record ?? PetRecord(petID: pet.id, kind: PetKind.reminder.rawValue)
        r.title = title.trimmingCharacters(in: .whitespaces)
        r.category = direction
        r.importance = importance
        r.nextDate = due
        r.repeatDays = repeatDays
        r.leadMinutes = lead
        r.notes = notes
        r.isDone = true
        if record == nil {
            r.date = Date.now
            modelContext.insert(r)
        }
        try? modelContext.save()
        PetReminderActions.schedule(r, pet: pet)
        FlightCenter.shared.fire("Напоминание сохранено", icon: "bell")
        dismiss()
    }

    private func delete(_ r: PetRecord) {
        NotificationManager.shared.cancelPetReminder(recordID: r.id)
        modelContext.delete(r)
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Визит к ветеринару

struct PetVisitEditView: View {
    let pet: Pet
    let record: PetRecord?
    var preset: String? = nil
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var visits: [PetRecord]

    @State private var typeKey: String?
    @State private var title = ""
    @State private var date = Date.now
    @State private var clinic = ""
    @State private var doctor = ""
    @State private var diagnosis = ""
    @State private var lead = 1440
    @State private var notes = ""
    @State private var photo: Data?
    @State private var showMore = false
    @State private var loaded = false

    init(pet: Pet, record: PetRecord?, preset: String? = nil) {
        self.pet = pet
        self.record = record
        self.preset = preset
        let pid = pet.id
        let k = PetKind.visit.rawValue
        _visits = Query(filter: #Predicate<PetRecord> { $0.petID == pid && $0.kind == k }, sort: \PetRecord.date, order: .reverse)
    }

    private var typeInfo: (String, String, String)? {
        PetCatalog.visitTypes.first { $0.0 == typeKey }
    }

    private var clinics: [String] {
        var seen: [String] = []
        for v in visits where !v.subtitle.isEmpty && !seen.contains(v.subtitle) { seen.append(v.subtitle) }
        return Array(seen.prefix(5))
    }

    var body: some View {
        Group {
            if typeKey == nil { typePicker } else { form }
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(typeKey == nil ? "Закрыть" : "Отмена") { dismiss() } }
        }
        .onAppear(perform: load)
    }

    // MARK: Выбор типа

    private var typePicker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Какой визит?").font(DS.title(30))
                    Text("Детали можно добавить позже").font(.subheadline).foregroundStyle(DS.inkSoft)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 3), spacing: DS.s8) {
                    ForEach(Array(PetCatalog.visitTypes.enumerated()), id: \.offset) { i, t in
                        Button {
                            withAnimation(DS.Motion.tap) {
                                typeKey = t.0
                                if title.isEmpty { title = t.2 }
                            }
                        } label: { typeTile(t, index: i) }
                            .buttonStyle(PressStyle())
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.top, DS.s16)
            .padding(.bottom, 40)
        }
    }

    private func typeTile(_ t: (String, String, String), index: Int) -> some View {
        VStack(spacing: 8) {
            Image(systemName: t.1).font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .glowTile(.pets, tl: 18, tr: 12, br: 18, bl: 18)
            Text(t.0).font(.system(.footnote, weight: .bold)).foregroundStyle(DS.ink).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 104)
        .background(GlassSurface(radius: DS.rM))
        .appear(index)
    }

    // MARK: Форма

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                header
                FieldCard(title: "Когда") { DatePicker("Дата и время", selection: $date, displayedComponents: [.date, .hourAndMinute]) }
                FieldCard(title: "Клиника") {
                    TextField("Где был визит", text: $clinic)
                    if !clinics.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(clinics, id: \.self) { c in
                                    Button { clinic = c } label: { AuroraChip(text: c, active: clinic == c) }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                FieldCard(title: "Больше деталей") {
                    DisclosureGroup("Врач и диагноз", isExpanded: $showMore) {
                        VStack(alignment: .leading, spacing: DS.s8) {
                            TextField("Врач", text: $doctor)
                            TextField("Диагноз или заключение", text: $diagnosis, axis: .vertical).lineLimit(1...4)
                        }
                        .padding(.top, DS.s8)
                    }
                    .tint(DS.accent)
                }
                reminderCard
                FieldCard(title: "Заметка") {
                    TextField("Что спросить у врача, что взять с собой", text: $notes, axis: .vertical).lineLimit(2...6)
                }
                FieldCard(title: "Документ или фото") {
                    if let photo { CoverImage(data: photo, height: 140).clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous)) }
                    PhotoSourceRow(data: $photo)
                    if photo != nil { Button("Убрать", role: .destructive) { photo = nil }.font(.footnote) }
                }
                PillButton(title: "Сохранить визит", systemImage: "checkmark", prominent: true) { save() }
                if let record {
                    Button(role: .destructive) { delete(record) } label: {
                        Label("Удалить визит", systemImage: "trash").frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        HStack(spacing: DS.s12) {
            Image(systemName: typeInfo?.1 ?? "stethoscope").font(.system(size: 24, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .glowTile(.pets, tl: 22, tr: 14, br: 22, bl: 22)
            VStack(alignment: .leading, spacing: 2) {
                TextField("Название визита", text: $title).font(.system(.title3, weight: .bold))
                Button("Сменить тип") { withAnimation(DS.Motion.tap) { typeKey = nil } }
                    .font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.accent)
            }
        }
    }

    @ViewBuilder
    private var reminderCard: some View {
        if date > Date.now {
            FieldCard(title: "Напоминание") {
                FlowLayout(spacing: 8) {
                    ForEach(PetCatalog.leadChoices, id: \.1) { opt in
                        Button { lead = opt.1 } label: { AuroraChip(text: opt.0, active: lead == opt.1) }.buttonStyle(.plain)
                    }
                }
                Text("Напомним в день визита и заранее, как выбрано.").font(.caption).foregroundStyle(DS.inkSoft)
            }
        } else {
            HStack(spacing: DS.s12) {
                Image(systemName: "bell.slash").foregroundStyle(DS.yellow)
                Text("Не напомним: это время уже прошло").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.yellow)
                Spacer(minLength: 0)
            }
            .padding(DS.s12)
            .background(GlassSurface())
        }
    }

    // MARK: Логика

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let r = record {
            typeKey = r.category.isEmpty ? "Другое" : r.category
            title = r.title; date = r.date; clinic = r.subtitle; doctor = r.doctor; diagnosis = r.diagnosis
            lead = r.leadMinutes; notes = r.notes; photo = r.photoData
            showMore = !doctor.isEmpty || !diagnosis.isEmpty
        } else if let preset, PetCatalog.visitTypes.contains(where: { $0.0 == preset }) {
            typeKey = preset
            title = PetCatalog.visitTypes.first { $0.0 == preset }?.2 ?? ""
        }
    }

    private func save() {
        let r = record ?? PetRecord(petID: pet.id, kind: PetKind.visit.rawValue)
        let name = title.trimmingCharacters(in: .whitespaces)
        r.date = date
        r.title = name.isEmpty ? (typeKey ?? "Визит") : name
        r.category = typeKey ?? ""
        r.subtitle = clinic
        r.doctor = doctor
        r.diagnosis = diagnosis
        r.notes = notes
        r.photoData = photo
        r.leadMinutes = lead
        r.isDone = date <= Date.now
        if record == nil {
            r.nextDate = nil
            modelContext.insert(r)
        }
        try? modelContext.save()
        if r.isDone {
            NotificationManager.shared.cancelPetReminder(recordID: r.id)
        } else {
            NotificationManager.shared.requestAuthorizationIfNeeded()
            NotificationManager.shared.schedulePetReminder(recordID: r.id, petName: pet.name, title: "Визит: " + r.title, date: date, importance: 0, leadMinutes: lead)
        }
        FlightCenter.shared.fire("Визит сохранён", icon: "stethoscope")
        dismiss()
    }

    private func delete(_ r: PetRecord) {
        NotificationManager.shared.cancelPetReminder(recordID: r.id)
        modelContext.delete(r)
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Лечение: курсы

struct PetTreatmentView: View {
    let pet: Pet
    let records: [PetRecord]
    let onAdd: (PetKind, String?) -> Void
    let onEdit: (PetRecord) -> Void
    @Environment(\.modelContext) private var modelContext

    private var courses: [PetRecord] { records.filter { $0.kind == PetKind.medication.rawValue } }
    private var logs: [PetRecord] { records.filter { $0.kind == PetKind.courseLog.rawValue } }
    private var active: [PetRecord] { courses.filter { $0.isScheduledCourse && $0.courseIsActive } }
    private var legacy: [PetRecord] { courses.filter { !$0.isScheduledCourse } }
    private var finished: [PetRecord] { courses.filter { $0.isScheduledCourse && !$0.courseIsActive } }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            if courses.isEmpty {
                emptyCard
            } else {
                todaySection
                if !active.isEmpty { coursesSection("АКТИВНЫЕ КУРСЫ", active) }
                if !legacy.isEmpty { coursesSection("ДРУГИЕ ЛЕКАРСТВА", legacy) }
                PillButton(title: "Начать курс", systemImage: "plus", prominent: true) { onAdd(.medication, nil) }
                if !finished.isEmpty { coursesSection("ЗАВЕРШЁННЫЕ", Array(finished.sorted { $0.date > $1.date }.prefix(6))) }
            }
        }
    }

    private var emptyCard: some View {
        VStack(spacing: DS.s12) {
            Image(systemName: "pills").font(.system(size: 30, weight: .semibold)).foregroundStyle(DS.accent)
                .frame(width: 72, height: 72).background(DS.accent.opacity(0.14), in: Circle())
            Text("Сейчас без лечения").font(.system(.title3, weight: .bold))
            Text("Курсы лекарств появятся здесь, когда ветеринар назначит лечение. Напомним о каждом приёме.")
                .font(.subheadline).foregroundStyle(DS.inkSoft).multilineTextAlignment(.center)
            PillButton(title: "Начать курс", systemImage: "plus", prominent: true) { onAdd(.medication, nil) }
        }
        .padding(DS.s24)
        .frame(maxWidth: .infinity)
        .background(GlassSurface(radius: DS.rL))
    }

    // MARK: Сегодня

    private var intakes: [(PetRecord, String)] {
        var out: [(PetRecord, String)] = []
        for c in active where c.courseOccurs(on: Date.now) {
            for t in c.tags.sorted() { out.append((c, t)) }
        }
        return out.sorted { $0.1 < $1.1 }
    }

    private func logFor(_ c: PetRecord, _ t: String) -> PetRecord? {
        let key = "\(c.id.uuidString)|\(t)"
        return logs.first { $0.extra == key && Calendar.current.isDateInToday($0.date) }
    }

    @ViewBuilder
    private var todaySection: some View {
        let items = intakes
        if !items.isEmpty {
            let doneCount = items.filter { logFor($0.0, $0.1) != nil }.count
            VStack(alignment: .leading, spacing: DS.s8) {
                HStack {
                    Text("СЕГОДНЯ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    Spacer()
                    Text("\(doneCount) из \(items.count)").font(.system(.caption, weight: .bold)).foregroundStyle(DS.inkSoft)
                }
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in intakeRow(item.0, item.1) }
            }
        }
    }

    private func intakeRow(_ c: PetRecord, _ t: String) -> some View {
        let done = logFor(c, t) != nil
        var detail = c.subtitle
        if !c.extra.isEmpty && c.extra != "В любое время" { detail += detail.isEmpty ? c.extra : " · " + c.extra }
        return HStack(spacing: 12) {
            Button { toggle(c, t) } label: {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28)).foregroundStyle(done ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).strikethrough(done)
                if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(2) }
                if !c.notes.isEmpty { Text(c.notes).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(2) }
            }
            Spacer(minLength: 0)
            Text(t).font(DS.number(15)).foregroundStyle(DS.ink)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .opacity(done ? 0.7 : 1)
        .sensoryFeedback(.success, trigger: done)
    }

    private func toggle(_ c: PetRecord, _ t: String) {
        if let existing = logFor(c, t) {
            modelContext.delete(existing)
        } else {
            let log = PetRecord(petID: pet.id, kind: PetKind.courseLog.rawValue, date: Date.now)
            log.extra = "\(c.id.uuidString)|\(t)"
            log.title = c.title
            modelContext.insert(log)
            FlightCenter.shared.fire(c.title + ": приём отмечен", icon: "checkmark")
        }
        try? modelContext.save()
    }

    // MARK: Курсы

    private func coursesSection(_ title: String, _ items: [PetRecord]) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            ForEach(items) { c in
                Button { onEdit(c) } label: { courseCard(c) }.buttonStyle(PressStyle())
            }
        }
    }

    private func courseCard(_ c: PetRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: DS.s12) {
                Image(systemName: "pills").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .glowTile(.pets, tl: 16, tr: 10, br: 16, bl: 16)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(1)
                    Text(courseLine(c)).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            if c.isScheduledCourse && c.durationDays > 0 {
                let day = min(c.courseDayNumber, c.durationDays)
                ProgressView(value: Double(day), total: Double(c.durationDays)).tint(DS.lime)
                Text("День \(day) из \(c.durationDays)").font(.caption).foregroundStyle(DS.inkSoft)
            }
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
    }

    private func courseLine(_ c: PetRecord) -> String {
        var parts: [String] = []
        if !c.category.isEmpty { parts.append(c.category) }
        if !c.subtitle.isEmpty { parts.append(c.subtitle) }
        if c.isScheduledCourse { parts.append(c.tags.sorted().joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Новый курс лекарств

struct PetCourseEditView: View {
    let pet: Pet
    let record: PetRecord?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var courses: [PetRecord]

    @State private var drug = ""
    @State private var form = "Таблетки"
    @State private var perDay = 1
    @State private var interval = 1
    @State private var times: [Date] = PetCourseEditView.defaultTimes(1)
    @State private var dose = "1 таблетка"
    @State private var condition = "В любое время"
    @State private var start = Calendar.current.startOfDay(for: Date.now)
    @State private var days = 7
    @State private var endless = false
    @State private var notes = ""
    @State private var remind = true
    @State private var loaded = false

    init(pet: Pet, record: PetRecord?) {
        self.pet = pet
        self.record = record
        let pid = pet.id
        let k = PetKind.medication.rawValue
        _courses = Query(filter: #Predicate<PetRecord> { $0.petID == pid && $0.kind == k }, sort: \PetRecord.date, order: .reverse)
    }

    static func defaultTimes(_ n: Int) -> [Date] {
        let slots: [String]
        switch n {
        case 1: slots = ["09:00"]
        case 2: slots = ["09:00", "21:00"]
        case 3: slots = ["08:00", "14:00", "20:00"]
        default: slots = ["08:00", "12:00", "16:00", "20:00"]
        }
        return slots.map { PetClock.date($0) }
    }

    private var recentDrugs: [String] {
        var seen: [String] = []
        for c in courses where !c.title.isEmpty && !seen.contains(c.title) { seen.append(c.title) }
        return Array(seen.prefix(6))
    }

    private var lastDay: Date? {
        guard !endless else { return nil }
        return Calendar.current.date(byAdding: .day, value: days - 1, to: start)
    }

    private var canSave: Bool { !drug.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .pets, icon: "pills", caption: pet.name, title: record == nil ? "Новый курс" : "Курс лекарств")
                drugCard
                formCard
                doseCard
                FieldCard(title: "Заметка · необязательно") {
                    TextField("Например: покрошить в корм, спрятать в лакомство", text: $notes, axis: .vertical).lineLimit(2...5)
                    Text("Заметка видна, когда отмечаешь приём.").font(.caption).foregroundStyle(DS.inkSoft)
                }
                FieldCard(title: "Напоминания") {
                    Toggle("Напоминать о каждом приёме", isOn: $remind)
                }
                PillButton(title: record == nil ? "Начать курс" : "Сохранить курс", systemImage: "checkmark", prominent: true) { save() }
                    .opacity(canSave ? 1 : 0.5)
                    .disabled(!canSave)
                if let record {
                    Button(role: .destructive) { delete(record) } label: {
                        Label("Удалить курс", systemImage: "trash").frame(maxWidth: .infinity).padding(.vertical, 12)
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
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
        .onAppear(perform: load)
        .onChange(of: perDay) { _, n in
            if n != times.count { times = PetCourseEditView.defaultTimes(n) }
        }
    }

    private var drugCard: some View {
        FieldCard(title: "Лекарство") {
            TextField("Название, как в рецепте", text: $drug).font(.system(.body, weight: .medium))
            if !recentDrugs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(recentDrugs, id: \.self) { d in
                            Button { drug = d } label: { AuroraChip(text: d, active: drug == d) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var formCard: some View {
        FieldCard(title: "Форма и частота") {
            PetChoiceChips(items: PetCatalog.courseForms, selection: form) { form = $0 }
            Stepper("Раз в день: \(perDay)", value: $perDay, in: 1...4)
            Text("Дни").font(.footnote).foregroundStyle(DS.inkSoft)
            FlowLayout(spacing: 8) {
                ForEach(PetCatalog.courseIntervals, id: \.1) { opt in
                    Button { interval = opt.1 } label: { AuroraChip(text: opt.0, active: interval == opt.1) }.buttonStyle(.plain)
                }
            }
            Text("Время приёма").font(.footnote).foregroundStyle(DS.inkSoft)
            ForEach(times.indices, id: \.self) { i in
                DatePicker("Приём \(i + 1)", selection: $times[i], displayedComponents: .hourAndMinute)
            }
        }
    }

    private var doseCard: some View {
        FieldCard(title: "Доза и длительность") {
            TextField("Сколько за раз", text: $dose)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(PetCatalog.courseDoses, id: \.self) { d in
                        Button { dose = d } label: { AuroraChip(text: d, active: dose == d) }.buttonStyle(.plain)
                    }
                }
            }
            Text("Условие").font(.footnote).foregroundStyle(DS.inkSoft)
            PetChoiceChips(items: PetCatalog.courseConditions, selection: condition) { condition = $0 }
            DatePicker("Начало", selection: $start, displayedComponents: .date)
            Toggle("Без конца", isOn: $endless.animation())
            if !endless {
                Stepper("Сколько дней: \(days)", value: $days, in: 1...365)
                if let lastDay {
                    Text("Последний приём: " + PetClock.long(lastDay)).font(.caption).foregroundStyle(DS.inkSoft)
                }
            }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let r = record else { return }
        drug = r.title
        form = r.category.isEmpty ? form : r.category
        dose = r.subtitle
        condition = r.extra.isEmpty ? condition : r.extra
        notes = r.notes
        interval = max(r.repeatDays, 1)
        start = r.courseStart
        endless = r.durationDays == 0
        days = max(r.durationDays, 7)
        remind = r.leadMinutes >= 0
        if r.isScheduledCourse {
            let sorted = r.tags.sorted()
            perDay = min(max(sorted.count, 1), 4)
            times = sorted.map { PetClock.date($0) }
        }
    }

    private func save() {
        let r = record ?? PetRecord(petID: pet.id, kind: PetKind.medication.rawValue)
        r.title = drug.trimmingCharacters(in: .whitespaces)
        r.category = form
        r.subtitle = dose
        r.extra = condition
        r.notes = notes
        r.repeatDays = interval
        r.date = start
        r.durationDays = endless ? 0 : days
        r.tags = times.map { PetClock.hm($0) }.sorted()
        r.leadMinutes = remind ? 0 : -1
        r.isDone = true
        r.nextDate = nil
        if record == nil { modelContext.insert(r) }
        try? modelContext.save()
        if remind {
            NotificationManager.shared.requestAuthorizationIfNeeded()
            NotificationManager.shared.schedulePetCourse(recordID: r.id, petName: pet.name, drug: r.title, dose: r.subtitle, times: r.tags, start: r.courseStart, end: r.courseEnd, interval: r.repeatDays)
        } else {
            NotificationManager.shared.cancelPetReminder(recordID: r.id)
        }
        FlightCenter.shared.fire("Курс сохранён", icon: "pills")
        dismiss()
    }

    private func delete(_ r: PetRecord) {
        NotificationManager.shared.cancelPetReminder(recordID: r.id)
        modelContext.delete(r)
        try? modelContext.save()
        dismiss()
    }
}
