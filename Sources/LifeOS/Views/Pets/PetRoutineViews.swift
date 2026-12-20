import SwiftUI
import SwiftData

/// Вкладка «Рутина»: неделя, расписание дня, привычки и ссылки на сон, заметки, моменты, календарь.
struct PetRoutineTab: View {
    let pet: Pet
    let records: [PetRecord]
    let onAdd: (PetKind, String?) -> Void
    let onEdit: (PetRecord) -> Void
    @Environment(\.modelContext) private var modelContext
    @State private var day = Calendar.current.startOfDay(for: .now)

    private var cal: Calendar { Calendar.current }

    private func list(_ k: PetKind) -> [PetRecord] { records.filter { $0.kind == k.rawValue } }

    private var weekDays: [Date] {
        let start = cal.dateInterval(of: .weekOfYear, for: .now)?.start ?? cal.startOfDay(for: .now)
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private var schedule: [PetRecord] {
        list(.routine).filter { $0.occurs(on: day) }.sorted { $0.minuteOfDay < $1.minuteOfDay }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            weekStrip
            scheduleSection
            habitsSection
            linksSection
        }
    }

    // MARK: Неделя

    private var weekStrip: some View {
        HStack(spacing: 6) {
            ForEach(weekDays, id: \.self) { d in
                let on = cal.isDate(d, inSameDayAs: day)
                Button { withAnimation(DS.Motion.tap) { day = d } } label: {
                    VStack(spacing: 4) {
                        Text(d.formatted(.dateTime.weekday(.abbreviated).locale(DS.ru))).font(.system(size: 11, weight: .semibold))
                        Text(d.formatted(.dateTime.day())).font(DS.number(16))
                    }
                    .foregroundStyle(on ? DS.onLime : DS.ink)
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background { dayBackground(on, today: cal.isDateInToday(d)) }
                }
                .buttonStyle(.plain)
            }
        }
        .sensoryFeedback(.selection, trigger: day)
    }

    @ViewBuilder
    private func dayBackground(_ on: Bool, today: Bool) -> some View {
        if on { Capsule().fill(DS.lime) } else {
            Capsule().fill(.ultraThinMaterial).overlay(Capsule().strokeBorder(today ? DS.accent : .white.opacity(0.14), lineWidth: today ? 1.4 : 0.8))
        }
    }

    // MARK: Расписание

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text((cal.isDateInToday(day) ? "РАСПИСАНИЕ НА СЕГОДНЯ" : "РАСПИСАНИЕ").uppercased())
                    .font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                Spacer()
                Button { onAdd(.routine, "Лакомство") } label: { Label("Лакомство", systemImage: "gift").font(.footnote.weight(.semibold)) }
                    .buttonStyle(PressStyle()).foregroundStyle(DS.ink)
                Button { onAdd(.routine, nil) } label: { Label("Добавить", systemImage: "plus").font(.footnote.weight(.semibold)) }
                    .buttonStyle(PressStyle()).foregroundStyle(DS.ink)
            }
            if schedule.isEmpty {
                EmptyHint(systemImage: "clock", text: "На этот день ничего нет. Создай рутину: кормление, прогулки, уход.")
            } else {
                ForEach(Array(schedule.enumerated()), id: \.element.id) { i, r in routineRow(r, index: i) }
            }
        }
    }

    private func logFor(_ r: PetRecord) -> PetRecord? {
        let id = r.id.uuidString
        return list(.routineLog).first { $0.extra == id && cal.isDate($0.date, inSameDayAs: day) }
    }

    private func routineRow(_ r: PetRecord, index: Int) -> some View {
        let done = logFor(r) != nil
        return HStack(spacing: 12) {
            Button { toggle(r) } label: {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28)).foregroundStyle(done ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            Button { onEdit(r) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).strikethrough(done)
                    Text(routineDetail(r)).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(2)
                }
                Spacer(minLength: 0)
                Text(r.date.formatted(.dateTime.hour().minute())).font(DS.number(15)).foregroundStyle(DS.ink)
            }
            .buttonStyle(.plain)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .opacity(done ? 0.7 : 1)
        .sensoryFeedback(.success, trigger: done)
    }

    private func routineDetail(_ r: PetRecord) -> String {
        var parts: [String] = []
        if !r.category.isEmpty { parts.append(r.category) }
        if r.value > 0 { parts.append(String(format: "%g г", r.value)) }
        if !r.subtitle.isEmpty { parts.append(r.subtitle) }
        return parts.joined(separator: " · ")
    }

    private func toggle(_ r: PetRecord) {
        if let existing = logFor(r) {
            modelContext.delete(existing)
        } else {
            let log = PetRecord(petID: pet.id, kind: PetKind.routineLog.rawValue, date: day == cal.startOfDay(for: .now) ? .now : day)
            log.extra = r.id.uuidString
            log.title = r.title
            modelContext.insert(log)
            FlightCenter.shared.fire(r.title + " выполнено", icon: "checkmark")
        }
        try? modelContext.save()
    }

    // MARK: Привычки

    private func count(_ h: PetRecord) -> Double {
        let id = h.id.uuidString
        return list(.habitLog).filter { $0.extra == id && cal.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + max($1.value, 1) }
    }

    private var habitsSection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text("ПРИВЫЧКИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                Spacer()
                Button { onAdd(.habit, nil) } label: { Label("Новая", systemImage: "plus").font(.footnote.weight(.semibold)) }
                    .buttonStyle(PressStyle()).foregroundStyle(DS.ink)
            }
            let habits = list(.habit)
            if habits.isEmpty {
                EmptyHint(systemImage: "checkmark.seal", text: "Привычки: прогулка, вода, игра, тренировка. Отмечай одним касанием.")
            } else {
                ForEach(habits) { h in habitRow(h) }
            }
        }
    }

    private func habitRow(_ h: PetRecord) -> some View {
        let n = count(h)
        let goal = max(h.value, 1)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(h.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                ProgressView(value: min(n, goal), total: goal).tint(DS.lime)
                Text(String(format: "%g из %g", n, goal)).font(.caption).foregroundStyle(DS.inkSoft)
            }
            Button { addHabitLog(h) } label: {
                Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(DS.onLime)
                    .frame(width: 40, height: 40).background(DS.lime, in: Circle())
            }
            .buttonStyle(PressStyle())
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .contextMenu {
            Button("Изменить") { onEdit(h) }
            Button("Убрать последнюю отметку") { removeLast(h) }
        }
    }

    private func addHabitLog(_ h: PetRecord) {
        let log = PetRecord(petID: pet.id, kind: PetKind.habitLog.rawValue, date: cal.isDateInToday(day) ? .now : day)
        log.extra = h.id.uuidString
        log.title = h.title
        log.value = 1
        modelContext.insert(log)
        try? modelContext.save()
        FlightCenter.shared.fire(h.title, icon: "checkmark")
    }

    private func removeLast(_ h: PetRecord) {
        let id = h.id.uuidString
        if let last = list(.habitLog).first(where: { $0.extra == id && cal.isDate($0.date, inSameDayAs: day) }) {
            modelContext.delete(last)
            try? modelContext.save()
        }
    }

    // MARK: Ссылки

    private var linksSection: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("ЕЩЁ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                link("Календарь ухода", "calendar", "calendar", .ideas, 0)
                link("Уход", "scissors", PetKind.care.rawValue, .energy, 1)
                link("Сон", "moon.zzz", PetKind.sleep.rawValue, .trips, 2)
                link("Заметки", "note.text", PetKind.note.rawValue, .tasks, 3)
                link("Наши моменты", "photo.on.rectangle", PetKind.moment.rawValue, .pets, 4)
                link("Лента жизни", "heart.text.square", "timeline", .goals, 5)
            }
        }
    }

    private func link(_ title: String, _ icon: String, _ kind: String, _ gamma: Gamma, _ i: Int) -> some View {
        NavigationLink(value: PetListRoute(petID: pet.id, kind: kind)) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(.subheadline, weight: .bold)).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(DS.s12)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .glowTile(gamma, tl: i % 2 == 0 ? 24 : 14, tr: i % 2 == 0 ? 14 : 24, br: 22, bl: 22)
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Календарь ухода

struct PetCalendarView: View {
    let pet: Pet
    @Query private var records: [PetRecord]
    @State private var month = Date.now
    @State private var selected = Date.now
    @State private var filter = "Все"
    @State private var editing: PetRecord?
    @State private var adding = false

    private let filters = ["Все", "Прививки", "Обработка", "Уход", "Визиты"]
    private var cal: Calendar { Calendar.current }

    init(pet: Pet) {
        self.pet = pet
        let pid = pet.id
        _records = Query(filter: #Predicate<PetRecord> { $0.petID == pid }, sort: \PetRecord.date)
    }

    private var kinds: [String] {
        switch filter {
        case "Прививки": return [PetKind.vaccine.rawValue]
        case "Обработка": return [PetKind.parasite.rawValue]
        case "Уход": return [PetKind.care.rawValue, PetKind.reminder.rawValue]
        case "Визиты": return [PetKind.visit.rawValue]
        default: return [PetKind.vaccine, .parasite, .care, .visit, .reminder].map(\.rawValue)
        }
    }

    private var relevant: [PetRecord] { records.filter { kinds.contains($0.kind) } }

    private func done(on d: Date) -> [PetRecord] { relevant.filter { $0.isDone && cal.isDate($0.date, inSameDayAs: d) } }
    private func planned(on d: Date) -> [PetRecord] {
        relevant.filter { r in
            guard let due = r.dueDate else { return false }
            return cal.isDate(due, inSameDayAs: d) && !(r.isDone && cal.isDate(r.date, inSameDayAs: d))
        }
    }

    private var cells: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: month) else { return [] }
        let first = interval.start
        let weekday = (cal.component(.weekday, from: first) + 5) % 7
        let count = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        var out: [Date?] = Array(repeating: nil, count: weekday)
        for i in 0..<count { out.append(cal.date(byAdding: .day, value: i, to: first)) }
        return out
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                PetBackButton()
                ScreenHeader(title: "Календарь ухода", subtitle: pet.name) {
                    CircleIconButton(systemImage: "plus") { adding = true }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filters, id: \.self) { f in
                            Button { filter = f } label: { AuroraChip(text: f, active: filter == f) }.buttonStyle(.plain)
                        }
                    }
                }
                monthCard
                legend
                dayList
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $adding) { NavigationStack { PetEditRouter(pet: pet, kind: .care, record: nil) } }
        .sheet(item: $editing) { r in NavigationStack { PetEditRouter(pet: pet, kind: r.kindValue, record: r) } }
    }

    private var monthCard: some View {
        VStack(spacing: DS.s12) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year().locale(DS.ru)).capitalized).font(.system(.headline, weight: .bold))
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
            }
            .foregroundStyle(DS.ink)
            HStack(spacing: 0) {
                ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) { w in
                    Text(w).font(.caption2.weight(.semibold)).foregroundStyle(DS.inkSoft).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                    if let d { dayCell(d) } else { Color.clear.frame(height: 44) }
                }
            }
        }
        .padding(DS.s16)
        .background(GlassSurface())
    }

    private func dayCell(_ d: Date) -> some View {
        let sel = cal.isDate(d, inSameDayAs: selected)
        let hasDone = !done(on: d).isEmpty
        let plan = planned(on: d)
        let overdue = plan.contains { ($0.dueDate ?? .now) < cal.startOfDay(for: .now) }
        return Button { selected = d } label: {
            VStack(spacing: 3) {
                Text(d.formatted(.dateTime.day())).font(.system(.subheadline, weight: cal.isDateInToday(d) ? .bold : .regular))
                HStack(spacing: 3) {
                    if hasDone { Circle().fill(DS.green).frame(width: 5, height: 5) }
                    if !plan.isEmpty { Circle().fill(overdue ? DS.red : DS.yellow).frame(width: 5, height: 5) }
                }
                .frame(height: 5)
            }
            .foregroundStyle(sel ? DS.onLime : DS.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background { if sel { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DS.lime) } }
        }
        .buttonStyle(.plain)
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(DS.green, "Выполнено")
            legendItem(DS.yellow, "Запланировано")
            legendItem(DS.red, "Пора обновить")
        }
        .font(.caption).foregroundStyle(DS.inkSoft)
    }

    private func legendItem(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t) }
    }

    @ViewBuilder
    private var dayList: some View {
        let items = done(on: selected) + planned(on: selected)
        Text(selected.formatted(.dateTime.day().month(.wide).locale(DS.ru)).uppercased())
            .font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
        if items.isEmpty {
            EmptyHint(systemImage: "calendar", text: "В этот день ничего нет.")
        } else {
            ForEach(Array(items.enumerated()), id: \.offset) { i, r in
                Button { editing = r } label: { PetRecordRow(record: r, index: i) }.buttonStyle(PressStyle())
            }
        }
    }

    private func shift(_ n: Int) {
        month = cal.date(byAdding: .month, value: n, to: month) ?? month
    }
}

// MARK: - Лента жизни

struct PetTimelineView: View {
    let pet: Pet
    @Query private var records: [PetRecord]
    @State private var editing: PetRecord?

    init(pet: Pet) {
        self.pet = pet
        let pid = pet.id
        _records = Query(filter: #Predicate<PetRecord> { $0.petID == pid }, sort: \PetRecord.date, order: .reverse)
    }

    private var items: [PetRecord] {
        let skip = Set([PetKind.routine, .routineLog, .habit, .habitLog, .weight, .courseLog, .food].map { $0.rawValue })
        return records.filter { !skip.contains($0.kind) }
    }

    private var birthdays: [(Int, Date)] {
        guard let b = pet.birthDate else { return [] }
        let cal = Calendar.current
        let years = cal.dateComponents([.year], from: b, to: .now).year ?? 0
        guard years > 0 else { return [] }
        return (1...years).reversed().compactMap { y in cal.date(byAdding: .year, value: y, to: b).map { (y, $0) } }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                PetBackButton()
                ScreenHeader(title: "Лента жизни", subtitle: pet.name)
                if items.isEmpty && birthdays.isEmpty {
                    EmptyHint(systemImage: "heart.text.square", text: "Здесь соберутся все события: визиты, прививки, заметки, моменты.")
                }
                ForEach(Array(birthdays.enumerated()), id: \.offset) { _, item in
                    let y = item.0
                    let d = item.1
                    HStack(spacing: 12) {
                        Text("🎂").font(.system(size: 26))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(pet.name): \(y) \(PetStore.plural(y, "год", "года", "лет"))!").font(.system(.headline, weight: .bold))
                            Text(d.formatted(.dateTime.day().month(.wide).year().locale(DS.ru))).font(.caption).opacity(0.85)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(.white)
                    .padding(DS.s12)
                    .glowTile(.pets, tl: 24, tr: 14, br: 24, bl: 24)
                }
                ForEach(Array(items.enumerated()), id: \.element.id) { i, r in
                    Button { editing = r } label: { PetRecordRow(record: r, index: i) }.buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { r in NavigationStack { PetEditRouter(pet: pet, kind: r.kindValue, record: r) } }
    }
}
