import SwiftUI
import SwiftData

// MARK: - Логика отметок рутины

enum PetCareLogic {
    static let autoTag = "auto"
    static let skipCategory = "skip"

    static func routines(_ records: [PetRecord], category: String) -> [PetRecord] {
        records.filter { $0.kind == PetKind.routine.rawValue && $0.category == category }
    }

    /// Отметка выполнения (без «пропусков») пункта рутины в день.
    static func log(for r: PetRecord, on day: Date, in records: [PetRecord]) -> PetRecord? {
        let id = r.id.uuidString
        let cal = Calendar.current
        return records.first {
            $0.kind == PetKind.routineLog.rawValue && $0.extra == id && $0.category != skipCategory && cal.isDate($0.date, inSameDayAs: day)
        }
    }

    static func currentFood(_ records: [PetRecord]) -> PetRecord? {
        let foods = records.filter { $0.kind == PetKind.food.rawValue }
        return foods.first { $0.extra == "current" } ?? foods.first
    }

    @MainActor
    static func mark(_ r: PetRecord, pet: Pet, at when: Date, records: [PetRecord], context: ModelContext) {
        let entry = PetRecord(petID: pet.id, kind: PetKind.routineLog.rawValue, date: when)
        entry.extra = r.id.uuidString
        entry.title = r.title
        entry.category = r.category
        entry.value = r.value
        context.insert(entry)
        if r.category == "Еда", r.value > 0, let food = currentFood(records) {
            food.value = max(0, food.value - r.value)
        }
    }

    /// Переключает отметку. Для автоотмечаемых пунктов снятая отметка превращается в «пропуск», чтобы её не поставили заново.
    @MainActor
    static func toggle(_ r: PetRecord, pet: Pet, day: Date, records: [PetRecord], context: ModelContext) {
        let cal = Calendar.current
        let id = r.id.uuidString
        let same = records.filter {
            $0.kind == PetKind.routineLog.rawValue && $0.extra == id && cal.isDate($0.date, inSameDayAs: day)
        }
        if let done = same.first(where: { $0.category != skipCategory }) {
            if done.category == "Еда", done.value > 0, let food = currentFood(records) { food.value += done.value }
            context.delete(done)
            if r.tags.contains(autoTag) && cal.isDateInToday(day) {
                let skip = PetRecord(petID: pet.id, kind: PetKind.routineLog.rawValue, date: day)
                skip.extra = id
                skip.category = skipCategory
                context.insert(skip)
            }
        } else {
            for s in same { context.delete(s) }
            let when = cal.isDateInToday(day) ? Date.now : PetClock.date(PetClock.hm(r.date), on: day)
            mark(r, pet: pet, at: when, records: records, context: context)
            FlightCenter.shared.fire(r.title + ": выполнено", icon: "checkmark")
        }
        try? context.save()
    }

    /// Ставит отметки пунктам с «отмечать автоматически», время которых уже наступило.
    @MainActor
    static func autoMark(pet: Pet, records: [PetRecord], context: ModelContext) {
        let now = Date.now
        let cal = Calendar.current
        var changed = false
        for r in records where r.kind == PetKind.routine.rawValue && r.tags.contains(autoTag) && r.occurs(on: now) {
            let at = PetClock.date(PetClock.hm(r.date), on: now)
            if at > now { continue }
            let id = r.id.uuidString
            let exists = records.contains {
                $0.kind == PetKind.routineLog.rawValue && $0.extra == id && cal.isDate($0.date, inSameDayAs: now)
            }
            if exists { continue }
            mark(r, pet: pet, at: at, records: records, context: context)
            changed = true
        }
        if changed { try? context.save() }
    }

    /// Ориентир дневной нормы сухого корма по весу и возрасту, в граммах.
    static func suggestedNorm(pet: Pet, records: [PetRecord]) -> Int {
        let weights = records.filter { $0.kind == PetKind.weight.rawValue }.sorted { $0.date > $1.date }
        guard let w = weights.first?.value, w > 0 else { return 300 }
        var perKg: Double
        switch pet.species {
        case "cat": perKg = 14
        case "dog": perKg = w < 5 ? 32 : 25
        default: return 300
        }
        if let b = pet.birthDate, (Calendar.current.dateComponents([.month], from: b, to: Date.now).month ?? 99) < 12 { perKg *= 1.4 }
        let raw = w * perKg
        return max(20, Int((raw / 5).rounded()) * 5)
    }

    static func minutesOfDay(_ d: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

// MARK: - Общие элементы

struct PetWeekStrip: View {
    @Binding var day: Date
    private var cal: Calendar { Calendar.mondayFirst }

    private var weekDays: [Date] {
        let start = cal.dateInterval(of: .weekOfYear, for: day)?.start ?? cal.startOfDay(for: day)
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        HStack(spacing: 4) {
            arrow("chevron.left", -7)
            ForEach(weekDays, id: \.self) { d in dayButton(d) }
            arrow("chevron.right", 7)
        }
        .sensoryFeedback(.selection, trigger: day)
    }

    private func arrow(_ icon: String, _ shift: Int) -> some View {
        Button {
            withAnimation(DS.Motion.tap) { day = cal.date(byAdding: .day, value: shift, to: day) ?? day }
        } label: {
            Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(DS.inkSoft).frame(width: 22, height: 40)
        }
        .buttonStyle(.plain)
    }

    private func dayButton(_ d: Date) -> some View {
        let on = cal.isDate(d, inSameDayAs: day)
        let today = cal.isDateInToday(d)
        return Button { withAnimation(DS.Motion.tap) { day = cal.startOfDay(for: d) } } label: {
            VStack(spacing: 3) {
                Text(d.formatted(.dateTime.weekday(.abbreviated).locale(DS.ru))).font(.system(size: 10, weight: .semibold))
                Text(d.formatted(.dateTime.day())).font(DS.number(15))
            }
            .foregroundStyle(on ? DS.onLime : DS.ink)
            .frame(maxWidth: .infinity).padding(.vertical, 8)
            .background {
                if on { Capsule().fill(DS.lime) } else {
                    Capsule().fill(.ultraThinMaterial).overlay(Capsule().strokeBorder(today ? DS.accent : .white.opacity(0.14), lineWidth: today ? 1.4 : 0.8))
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct PetTimelinePoint: Identifiable {
    let id = UUID()
    let minute: Int
    /// 0 ожидает, 1 выполнено, 2 пропущено
    let state: Int
}

struct PetDayTimeline: View {
    let points: [PetTimelinePoint]
    let showNow: Bool

    private var nowFraction: CGFloat {
        CGFloat(PetCareLogic.minutesOfDay(Date.now)) / 1440
    }

    private func color(_ state: Int) -> Color {
        switch state {
        case 1: return DS.green
        case 2: return DS.red
        default: return DS.yellow
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(DS.ink.opacity(0.1)).frame(height: 8)
                    if showNow {
                        Capsule().fill(DS.lime.opacity(0.7)).frame(width: max(8, w * nowFraction), height: 8)
                    }
                    ForEach(points) { p in
                        Circle().fill(color(p.state)).frame(width: 18, height: 18)
                            .overlay(Circle().strokeBorder(.white.opacity(0.8), lineWidth: 2))
                            .offset(x: max(0, min(w - 18, w * CGFloat(p.minute) / 1440 - 9)))
                    }
                }
                .frame(height: 20)
            }
            .frame(height: 20)
            HStack {
                ForEach(["0", "6", "12", "18", "24"], id: \.self) { t in
                    Text(t).font(.system(size: 10, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    if t != "24" { Spacer() }
                }
            }
        }
        .padding(DS.s12)
        .background(GlassSurface())
    }
}

// MARK: - Типовой график

enum PetTypicalMode: String, Identifiable {
    case feeding, walks
    var id: String { rawValue }
}

struct PetTypicalScheduleSheet: View {
    let pet: Pet
    let mode: PetTypicalMode
    let records: [PetRecord]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var count = 3
    @State private var amountText = ""
    @State private var loaded = false

    private var feeding: Bool { mode == .feeding }

    private var amount: Int { Int(amountText.replacingOccurrences(of: ",", with: ".").split(separator: ".").first ?? "") ?? 0 }

    private var slots: [(String, String)] {
        if feeding {
            switch count {
            case 2: return [("Завтрак", "08:00"), ("Ужин", "19:00")]
            case 4: return [("Завтрак", "08:00"), ("Обед", "12:00"), ("Полдник", "16:00"), ("Ужин", "20:00")]
            default: return [("Завтрак", "08:00"), ("Обед", "13:00"), ("Ужин", "18:00")]
            }
        }
        switch count {
        case 2: return [("Утренняя прогулка", "08:00"), ("Вечерняя прогулка", "19:00")]
        case 4: return [("Утренняя прогулка", "07:30"), ("Дневная прогулка", "12:00"), ("Вечерняя прогулка", "16:30"), ("Ночная прогулка", "21:30")]
        default: return [("Утренняя прогулка", "08:00"), ("Дневная прогулка", "14:00"), ("Вечерняя прогулка", "20:00")]
        }
    }

    /// Порция на один приём или длительность одной прогулки.
    private var perItem: Int {
        feeding ? max(5, Int((Double(amount) / Double(count) / 5).rounded()) * 5) : max(5, amount)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    AuroraBanner(gamma: .pets, icon: feeding ? "fork.knife" : "figure.walk", caption: pet.name, title: feeding ? "Типовой график кормления" : "Типовой график прогулок")
                    FieldCard(title: feeding ? "Приёмов в день" : "Прогулок в день") {
                        PetChoiceChips(items: ["2", "3", "4"], selection: String(count)) { count = Int($0) ?? 3 }
                    }
                    FieldCard(title: feeding ? "Дневная норма, г" : "Длительность одной прогулки, мин") {
                        TextField(feeding ? "300" : "20", text: $amountText).keyboardType(.numberPad).font(DS.number(28))
                        if feeding {
                            Text("Ориентир для сухого корма по весу и возрасту. Точную норму уточни у ветеринара и на упаковке корма.")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }
                    FieldCard(title: "Что создадим") {
                        ForEach(Array(slots.enumerated()), id: \.offset) { _, s in
                            HStack {
                                Text(s.1).font(DS.number(15)).foregroundStyle(DS.ink)
                                Text(s.0).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                                Spacer()
                                Text(feeding ? "\(perItem) г" : "\(perItem) мин").font(.subheadline).foregroundStyle(DS.inkSoft)
                            }
                        }
                        Text("Каждый день, с напоминанием. Потом любой пункт можно изменить.").font(.caption).foregroundStyle(DS.inkSoft)
                    }
                    PillButton(title: "Создать график", systemImage: "checkmark", prominent: true) { create() }
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, 40)
            }
            .warmScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if feeding {
                    let young = (pet.birthDate.flatMap { Calendar.current.dateComponents([.month], from: $0, to: Date.now).month } ?? 99) < 6
                    count = young ? 3 : 2
                    amountText = String(PetCareLogic.suggestedNorm(pet: pet, records: records))
                } else {
                    count = 3
                    amountText = "20"
                }
            }
        }
        .presentationDetents([.large])
    }

    private func create() {
        let cat = feeding ? "Еда" : "Прогулка"
        for s in slots {
            let r = PetRecord(petID: pet.id, kind: PetKind.routine.rawValue, date: PetClock.date(s.1))
            r.title = s.0
            r.category = cat
            r.value = Double(perItem)
            r.unit = feeding ? "г" : "мин"
            r.repeatDays = 1
            r.leadMinutes = 0
            r.tags = [PetCareLogic.autoTag]
            modelContext.insert(r)
            NotificationManager.shared.requestAuthorizationIfNeeded()
            NotificationManager.shared.schedulePetRoutine(recordID: r.id, petName: pet.name, title: r.title, time: r.date, repeatDays: 1)
        }
        try? modelContext.save()
        FlightCenter.shared.fire(feeding ? "График кормления создан" : "График прогулок создан", icon: feeding ? "fork.knife" : "figure.walk")
        dismiss()
    }
}

// MARK: - Приём или прогулка вне графика

struct PetExtraLogSheet: View {
    let pet: Pet
    let mode: PetTypicalMode
    let records: [PetRecord]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var when = Date.now
    @State private var amountText = ""
    @State private var note = ""

    private var feeding: Bool { mode == .feeding }
    private var amount: Double { Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    AuroraBanner(gamma: .pets, icon: feeding ? "fork.knife" : "figure.walk", caption: pet.name, title: feeding ? "Приём вне графика" : "Прогулка вне графика")
                    FieldCard(title: "Когда") { DatePicker("Время", selection: $when, in: ...Date.now, displayedComponents: [.date, .hourAndMinute]) }
                    FieldCard(title: feeding ? "Сколько, г" : "Сколько минут") {
                        TextField(feeding ? "50" : "15", text: $amountText).keyboardType(.decimalPad).font(DS.number(28))
                    }
                    FieldCard(title: "Заметка") { TextField(feeding ? "Что давали" : "Куда ходили", text: $note) }
                    PillButton(title: "Записать", systemImage: "checkmark", prominent: true) { save() }
                        .opacity(amount > 0 ? 1 : 0.5)
                        .disabled(amount <= 0)
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, 40)
            }
            .warmScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let log = PetRecord(petID: pet.id, kind: PetKind.routineLog.rawValue, date: when)
        log.extra = "extra"
        log.category = feeding ? "Еда" : "Прогулка"
        log.title = note.isEmpty ? (feeding ? "Вне графика" : "Прогулка вне графика") : note
        log.value = amount
        modelContext.insert(log)
        if feeding, let food = PetCareLogic.currentFood(records) { food.value = max(0, food.value - amount) }
        try? modelContext.save()
        FlightCenter.shared.fire("Записано", icon: feeding ? "fork.knife" : "figure.walk")
        dismiss()
    }
}

// MARK: - Запасы корма

struct PetFoodStockSheet: View {
    let pet: Pet
    let records: [PetRecord]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var packText = ""

    private var foods: [PetRecord] { records.filter { $0.kind == PetKind.food.rawValue }.sorted { $0.createdAt > $1.createdAt } }
    private var pack: Double { Double(packText.replacingOccurrences(of: ",", with: ".")) ?? 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    AuroraBanner(gamma: .pets, icon: "bag", caption: pet.name, title: "Запасы корма")
                    Text("Остаток уменьшается с каждым отмеченным кормлением.").font(.footnote).foregroundStyle(DS.inkSoft)
                    FieldCard(title: "Добавить корм") {
                        TextField("Название или бренд", text: $name).font(.system(.body, weight: .medium))
                        HStack {
                            TextField("Вес упаковки", text: $packText).keyboardType(.decimalPad).font(DS.number(24))
                            Text("г").foregroundStyle(DS.inkSoft)
                        }
                        PillButton(title: "Добавить", systemImage: "plus", prominent: true) { add() }
                            .opacity(canAdd ? 1 : 0.5)
                            .disabled(!canAdd)
                    }
                    if !foods.isEmpty {
                        Text("МОЙ КОРМ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        ForEach(foods) { f in foodRow(f) }
                    }
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, 40)
            }
            .warmScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private var canAdd: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && pack > 0 }

    private func foodRow(_ f: PetRecord) -> some View {
        let current = PetCareLogic.currentFood(records)?.id == f.id
        return HStack(spacing: DS.s12) {
            Image(systemName: current ? "checkmark.circle.fill" : "bag").font(.system(size: 20)).foregroundStyle(current ? DS.green : DS.inkSoft)
            VStack(alignment: .leading, spacing: 2) {
                Text(f.title).font(.system(.subheadline, weight: .bold)).foregroundStyle(DS.ink).lineLimit(1)
                Text(String(format: "Осталось %g г", f.value.rounded())).font(.caption).foregroundStyle(f.value <= 0 ? DS.red : DS.inkSoft)
            }
            Spacer(minLength: 0)
            Menu {
                if !current { Button("Сделать текущим") { makeCurrent(f) } }
                Button("Пополнить на упаковку") { f.value += pack > 0 ? pack : 1000; try? modelContext.save() }
                Button("Удалить", role: .destructive) { modelContext.delete(f); try? modelContext.save() }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 20)).foregroundStyle(DS.inkSoft)
            }
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
    }

    private func makeCurrent(_ f: PetRecord) {
        for o in foods { o.extra = o.id == f.id ? "current" : "" }
        try? modelContext.save()
    }

    private func add() {
        let r = PetRecord(petID: pet.id, kind: PetKind.food.rawValue, date: Date.now)
        r.title = name.trimmingCharacters(in: .whitespaces)
        r.value = pack
        r.unit = "г"
        modelContext.insert(r)
        for o in foods { o.extra = "" }
        r.extra = "current"
        try? modelContext.save()
        name = ""
        packText = ""
    }
}

// MARK: - Кормление

struct PetFeedingView: View {
    let pet: Pet
    @Environment(\.modelContext) private var modelContext
    @Query private var records: [PetRecord]
    @State private var day = Calendar.current.startOfDay(for: Date.now)
    @State private var editing: PetRecord?
    @State private var addingMeal = false
    @State private var typical: PetTypicalMode?
    @State private var extra: PetTypicalMode?
    @State private var stock = false

    init(pet: Pet) {
        self.pet = pet
        let pid = pet.id
        _records = Query(filter: #Predicate<PetRecord> { $0.petID == pid }, sort: \PetRecord.date)
    }

    private var cal: Calendar { Calendar.mondayFirst }
    private var allMeals: [PetRecord] { PetCareLogic.routines(records, category: "Еда") }
    private var meals: [PetRecord] { allMeals.filter { $0.occurs(on: day) }.sorted { $0.minuteOfDay < $1.minuteOfDay } }

    private var dayLogs: [PetRecord] {
        records.filter {
            $0.kind == PetKind.routineLog.rawValue && $0.category == "Еда" && cal.isDate($0.date, inSameDayAs: day)
        }
    }

    private var planned: Double { meals.reduce(0) { $0 + $1.value } }
    private var eaten: Double { dayLogs.reduce(0) { $0 + $1.value } }
    private var extraLogs: [PetRecord] { dayLogs.filter { $0.extra == "extra" }.sorted { $0.date < $1.date } }

    private func state(_ r: PetRecord) -> Int {
        if PetCareLogic.log(for: r, on: day, in: records) != nil { return 1 }
        let at = PetClock.date(PetClock.hm(r.date), on: day)
        return at < Date.now ? 2 : 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                PetBackButton()
                ScreenHeader(title: "Кормление", subtitle: pet.name) {
                    CircleIconButton(systemImage: "plus") { addingMeal = true }
                }
                summary
                PetDayTimeline(points: meals.map { PetTimelinePoint(minute: $0.minuteOfDay, state: state($0)) }, showNow: cal.isDateInToday(day))
                PetWeekStrip(day: $day)
                mealsSection
                actions
                stockCard
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { PetCareLogic.autoMark(pet: pet, records: records, context: modelContext) }
        .sheet(item: $editing) { r in NavigationStack { PetEditRouter(pet: pet, kind: r.kindValue, record: r) } }
        .sheet(isPresented: $addingMeal) { NavigationStack { PetEditRouter(pet: pet, kind: .routine, record: nil, preset: "feed") } }
        .sheet(item: $typical) { m in PetTypicalScheduleSheet(pet: pet, mode: m, records: records) }
        .sheet(item: $extra) { m in PetExtraLogSheet(pet: pet, mode: m, records: records) }
        .sheet(isPresented: $stock) { PetFoodStockSheet(pet: pet, records: records) }
    }

    private var summary: some View {
        let fraction = planned > 0 ? min(eaten / planned, 1) : 0
        return VStack(alignment: .leading, spacing: DS.s8) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ДНЕВНАЯ НОРМА").font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                    Text(String(format: "%g г", planned)).font(DS.number(34))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("СЪЕДЕНО").font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                    Text(String(format: "%g г", eaten)).font(DS.number(24))
                }
            }
            ProgressView(value: fraction).tint(DS.lime)
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.pets, tl: 32, tr: 32, br: 32, bl: 14)
    }

    @ViewBuilder
    private var mealsSection: some View {
        HStack {
            Text(cal.isDateInToday(day) ? "ПРИЁМЫ СЕГОДНЯ" : "ПРИЁМЫ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            Spacer()
            if !allMeals.isEmpty {
                Text("\(allMeals.count) \(PetStore.plural(allMeals.count, "приём", "приёма", "приёмов")) в день").font(.caption).foregroundStyle(DS.inkSoft)
            }
        }
        if allMeals.isEmpty {
            VStack(spacing: DS.s12) {
                EmptyHint(systemImage: "fork.knife", text: "Расписания кормления пока нет. Создай типовое одним касанием или добавь приёмы вручную.")
                PillButton(title: "Создать типовой график", systemImage: "wand.and.stars", prominent: true) { typical = .feeding }
            }
        } else if meals.isEmpty && extraLogs.isEmpty {
            EmptyHint(systemImage: "fork.knife", text: "В этот день приёмов нет.")
        } else {
            ForEach(Array(meals.enumerated()), id: \.element.id) { i, r in mealRow(r, index: i) }
        }
        ForEach(extraLogs) { l in extraRow(l) }
    }

    private func mealRow(_ r: PetRecord, index: Int) -> some View {
        let s = state(r)
        let statusText = s == 1 ? "Выполнено" : (s == 2 ? "Пропущено" : "Ожидает")
        let statusColor = s == 1 ? DS.green : (s == 2 ? DS.red : DS.inkSoft)
        var detail = String(format: "%g г", r.value)
        if !r.subtitle.isEmpty { detail += " · " + r.subtitle }
        if r.tags.contains(PetCareLogic.autoTag) { detail += " · авто" }
        return HStack(spacing: 12) {
            Button {
                PetCareLogic.toggle(r, pet: pet, day: day, records: records, context: modelContext)
            } label: {
                Image(systemName: s == 1 ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28)).foregroundStyle(s == 1 ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            Button { editing = r } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).strikethrough(s == 1)
                    Text(detail).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(1)
                    Text(statusText).font(.system(.caption, weight: .bold)).foregroundStyle(statusColor)
                }
                Spacer(minLength: 0)
                Text(PetClock.hm(r.date)).font(DS.number(15)).foregroundStyle(DS.ink)
            }
            .buttonStyle(.plain)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .opacity(s == 1 ? 0.75 : 1)
        .sensoryFeedback(.success, trigger: s == 1)
        .appear(index)
    }

    private func extraRow(_ l: PetRecord) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "plus.circle.fill").font(.system(size: 24)).foregroundStyle(DS.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(l.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                Text(String(format: "%g г · вне графика", l.value)).font(.caption).foregroundStyle(DS.inkSoft)
            }
            Spacer(minLength: 0)
            Text(PetClock.hm(l.date)).font(DS.number(15)).foregroundStyle(DS.ink)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .contextMenu {
            Button("Удалить", role: .destructive) {
                if let food = PetCareLogic.currentFood(records) { food.value += l.value }
                modelContext.delete(l)
                try? modelContext.save()
            }
        }
    }

    private var actions: some View {
        HStack(spacing: DS.s8) {
            PillButton(title: "Вне графика", systemImage: "plus", prominent: false) { extra = .feeding }
            if !allMeals.isEmpty {
                PillButton(title: "Типовой график", systemImage: "wand.and.stars", prominent: false) { typical = .feeding }
            }
        }
    }

    private var stockCard: some View {
        let food = PetCareLogic.currentFood(records)
        let dailyNorm = allMeals.filter { $0.repeatDays == 1 }.reduce(0) { $0 + $1.value }
        var line = "Добавь корм, чтобы следить за остатком"
        if let food {
            line = String(format: "Осталось %g г", food.value.rounded())
            if dailyNorm > 0 && food.value > 0 { line += " · хватит примерно на \(Int(food.value / dailyNorm)) дн." }
            if food.value <= 0 { line = "Закончился. Пора докупить" }
        }
        return Button { stock = true } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: "bag").font(.system(size: 20, weight: .semibold)).foregroundStyle(DS.accent)
                    .frame(width: 44, height: 44).background(DS.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(food?.title ?? "Запасы корма").font(.system(.subheadline, weight: .bold)).foregroundStyle(DS.ink).lineLimit(1)
                    Text(line).font(.caption).foregroundStyle((food?.value ?? 1) <= 0 ? DS.red : DS.inkSoft).lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(DS.inkSoft)
            }
            .padding(DS.s12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassSurface())
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Прогулки

struct PetWalksView: View {
    let pet: Pet
    @Environment(\.modelContext) private var modelContext
    @Query private var records: [PetRecord]
    @AppStorage private var walkGoal: Int
    @Query(sort: \Pet.sortOrder) private var allPets: [Pet]
    @State private var tracking = false
    @State private var shownWalk: PetWalkResult?
    @State private var day = Calendar.current.startOfDay(for: Date.now)
    @State private var editing: PetRecord?
    @State private var addingWalk = false
    @State private var typical: PetTypicalMode?
    @State private var extra: PetTypicalMode?

    init(pet: Pet) {
        self.pet = pet
        let pid = pet.id
        _records = Query(filter: #Predicate<PetRecord> { $0.petID == pid }, sort: \PetRecord.date)
        _walkGoal = AppStorage(wrappedValue: 40, "petWalkGoal-" + pet.id.uuidString)
    }

    private var cal: Calendar { Calendar.mondayFirst }
    private var allWalks: [PetRecord] { PetCareLogic.routines(records, category: "Прогулка") }
    private var walks: [PetRecord] { allWalks.filter { $0.occurs(on: day) }.sorted { $0.minuteOfDay < $1.minuteOfDay } }

    private func logs(on d: Date) -> [PetRecord] {
        records.filter {
            $0.kind == PetKind.routineLog.rawValue && $0.category == "Прогулка" && cal.isDate($0.date, inSameDayAs: d)
        }
    }

    private var dayMinutes: Double { logs(on: day).reduce(0) { $0 + $1.value } }
    private var plannedMinutes: Double { walks.reduce(0) { $0 + $1.value } }
    private var extraLogs: [PetRecord] { logs(on: day).filter { $0.extra == "extra" }.sorted { $0.date < $1.date } }
    private var doneCount: Int { logs(on: day).count }

    private func state(_ r: PetRecord) -> Int {
        if PetCareLogic.log(for: r, on: day, in: records) != nil { return 1 }
        return PetClock.date(PetClock.hm(r.date), on: day) < Date.now ? 2 : 0
    }

    private var weekBars: [(Date, Double)] {
        let start = cal.dateInterval(of: .weekOfYear, for: day)?.start ?? cal.startOfDay(for: day)
        return (0..<7).compactMap { i -> (Date, Double)? in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            return (d, logs(on: d).reduce(0) { $0 + $1.value })
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                PetBackButton()
                ScreenHeader(title: "Прогулки", subtitle: pet.name) {
                    CircleIconButton(systemImage: "plus") { addingWalk = true }
                }
                summary
                liveWalk
                PetDayTimeline(points: walks.map { PetTimelinePoint(minute: $0.minuteOfDay, state: state($0)) }, showNow: cal.isDateInToday(day))
                PetWeekStrip(day: $day)
                walksSection
                actions
                weekCard
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { PetCareLogic.autoMark(pet: pet, records: records, context: modelContext) }
        .sheet(item: $editing) { r in NavigationStack { PetEditRouter(pet: pet, kind: r.kindValue, record: r) } }
        .sheet(isPresented: $addingWalk) { NavigationStack { PetEditRouter(pet: pet, kind: .routine, record: nil, preset: "walk") } }
        .sheet(item: $typical) { m in PetTypicalScheduleSheet(pet: pet, mode: m, records: records) }
        .sheet(item: $extra) { m in PetExtraLogSheet(pet: pet, mode: m, records: records) }
        .sheet(item: $shownWalk) { r in PetWalkSummaryView(result: r) }
        .fullScreenCover(isPresented: $tracking) { PetWalkTrackerView(pets: allPets, initial: pet) }
    }

    private var dayDistance: Double { logs(on: day).reduce(0) { $0 + $1.distance } }

    private var summary: some View {
        HStack(alignment: .center, spacing: DS.s16) {
            VStack(alignment: .leading, spacing: DS.s8) {
                Text("АКТИВНОСТЬ ЗА ДЕНЬ").font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(String(format: "%g", dayMinutes)).font(DS.number(40))
                    Text("мин").font(.system(.title3, weight: .semibold)).opacity(0.9)
                }
                if dayDistance > 0 {
                    Text(String(format: "%.2f км", dayDistance / 1000).replacingOccurrences(of: ".", with: ","))
                        .font(.system(.subheadline, weight: .semibold)).opacity(0.95)
                }
                Text("Прогулок: \(doneCount) из \(max(walks.count, doneCount))")
                    .font(.system(.footnote, weight: .semibold)).opacity(0.85)
            }
            Spacer(minLength: 0)
            Menu {
                ForEach([20, 30, 40, 60, 90], id: \.self) { g in Button("Цель \(g) мин") { walkGoal = g } }
            } label: {
                PetGoalRing(progress: dayMinutes / Double(max(walkGoal, 1)), value: "\(Int(dayMinutes))", caption: "из \(walkGoal) мин")
            }
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.trips, tl: 32, tr: 32, br: 32, bl: 14)
    }

    private var liveWalk: some View {
        Button { tracking = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "location.fill")
                Text("Начать прогулку с GPS").font(.system(.subheadline, weight: .bold))
            }
            .foregroundStyle(DS.onLime)
            .frame(maxWidth: .infinity).padding(.vertical, 16)
            .background(DS.lime, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }

    @ViewBuilder
    private var walksSection: some View {
        HStack {
            Text(cal.isDateInToday(day) ? "ПРОГУЛКИ СЕГОДНЯ" : "ПРОГУЛКИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            Spacer()
            if !allWalks.isEmpty {
                Text("\(allWalks.count) в день").font(.caption).foregroundStyle(DS.inkSoft)
            }
        }
        if allWalks.isEmpty {
            VStack(spacing: DS.s12) {
                EmptyHint(systemImage: "figure.walk", text: "Расписания прогулок пока нет. Создай типовое или добавь вручную.")
                PillButton(title: "Создать типовой график", systemImage: "wand.and.stars", prominent: true) { typical = .walks }
            }
        } else if walks.isEmpty && extraLogs.isEmpty {
            EmptyHint(systemImage: "figure.walk", text: "В этот день прогулок нет.")
        } else {
            ForEach(Array(walks.enumerated()), id: \.element.id) { i, r in walkRow(r, index: i) }
        }
        ForEach(extraLogs) { l in extraRow(l) }
    }

    private func walkRow(_ r: PetRecord, index: Int) -> some View {
        let s = state(r)
        let statusText = s == 1 ? "Выполнено" : (s == 2 ? "Пропущено" : "Ожидает")
        let statusColor = s == 1 ? DS.green : (s == 2 ? DS.red : DS.inkSoft)
        var detail = r.value > 0 ? String(format: "~%g мин", r.value) : "Без длительности"
        if r.tags.contains(PetCareLogic.autoTag) { detail += " · авто" }
        return HStack(spacing: 12) {
            Button {
                PetCareLogic.toggle(r, pet: pet, day: day, records: records, context: modelContext)
            } label: {
                Image(systemName: s == 1 ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28)).foregroundStyle(s == 1 ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            Button { editing = r } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).strikethrough(s == 1)
                    Text(detail).font(.footnote).foregroundStyle(DS.inkSoft)
                    Text(statusText).font(.system(.caption, weight: .bold)).foregroundStyle(statusColor)
                }
                Spacer(minLength: 0)
                Text(PetClock.hm(r.date)).font(DS.number(15)).foregroundStyle(DS.ink)
            }
            .buttonStyle(.plain)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
        .opacity(s == 1 ? 0.75 : 1)
        .sensoryFeedback(.success, trigger: s == 1)
        .appear(index)
    }

    private func extraRow(_ l: PetRecord) -> some View {
        let coords = PetRouteStore.decode(l.routeData)
        var detail = String(format: "%g мин", l.value)
        if l.distance > 0 { detail += String(format: " · %.2f км", l.distance / 1000).replacingOccurrences(of: ".", with: ",") }
        if coords.isEmpty { detail += " · вне графика" }
        return Button {
            if !coords.isEmpty { shownWalk = PetWalkResult(record: l, name: pet.name) }
        } label: {
            HStack(spacing: 12) {
                if coords.count > 1 {
                    PetRouteShape(coords: coords)
                        .stroke(DS.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .padding(4)
                        .frame(width: 48, height: 48)
                        .background(DS.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                } else {
                    Image(systemName: "plus.circle.fill").font(.system(size: 24)).foregroundStyle(DS.accent).frame(width: 48, height: 48)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(l.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                    Text(detail).font(.caption).foregroundStyle(DS.inkSoft)
                }
                Spacer(minLength: 0)
                Text(PetClock.hm(l.date)).font(DS.number(15)).foregroundStyle(DS.ink)
            }
            .padding(DS.s12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassSurface())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Удалить", role: .destructive) { modelContext.delete(l); try? modelContext.save() }
        }
    }

    private var actions: some View {
        HStack(spacing: DS.s8) {
            PillButton(title: "Вне графика", systemImage: "plus", prominent: false) { extra = .walks }
            if !allWalks.isEmpty {
                PillButton(title: "Типовой график", systemImage: "wand.and.stars", prominent: false) { typical = .walks }
            }
        }
    }

    private var weekCard: some View {
        let bars = weekBars
        let top = max(bars.map { $0.1 }.max() ?? 1, 1)
        let total = bars.reduce(0) { $0 + $1.1 }
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text("НЕДЕЛЯ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                Spacer()
                Text(String(format: "%g мин", total)).font(.system(.footnote, weight: .bold)).foregroundStyle(DS.ink)
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(bars.enumerated()), id: \.offset) { _, b in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(b.1 > 0 ? DS.lime : DS.ink.opacity(0.1))
                            .frame(height: max(6, 70 * CGFloat(b.1 / top)))
                        Text(b.0.formatted(.dateTime.weekday(.narrow).locale(DS.ru))).font(.system(size: 10, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 90, alignment: .bottom)
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
    }
}
