import SwiftUI
import SwiftData

// MARK: - Корзина

struct TaskTrashView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrashedTask.deletedAt, order: .reverse) private var items: [TrashedTask]
    @State private var confirmClear = false

    var body: some View {
        SetScreen(title: "Корзина") {
            if items.isEmpty {
                EmptyHint(systemImage: "trash", text: "Корзина пуста.\nУдалённые задачи хранятся здесь 14 дней.")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 70)
            } else {
                SetGroup(footer: "Задачи удаляются насовсем через \(TaskTrash.keepDays) дней.") {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { SetDivider() }
                        SetRow(icon: "checklist", color: DS.gray, title: item.title.isEmpty ? "Без названия" : item.title,
                               subtitle: "Удалена \(item.deletedAt.formatted(.relative(presentation: .named))) · осталось \(TaskTrash.daysLeft(item)) дн.") {
                            HStack(spacing: 14) {
                                Button {
                                    withAnimation(DS.Motion.move) { TaskTrash.restore(item, in: modelContext) }
                                    FlightCenter.shared.fire("Задача возвращена", icon: "arrow.uturn.backward")
                                } label: {
                                    Image(systemName: "arrow.uturn.backward.circle.fill").font(.system(size: 26)).foregroundStyle(DS.accent)
                                }
                                Button(role: .destructive) {
                                    withAnimation(DS.Motion.move) { modelContext.delete(item); try? modelContext.save() }
                                } label: {
                                    Image(systemName: "xmark.circle.fill").font(.system(size: 26)).foregroundStyle(DS.inkSoft.opacity(0.6))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .toolbar {
            if !items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Очистить", role: .destructive) { confirmClear = true }.foregroundStyle(DS.red)
                }
            }
        }
        .confirmationDialog("Удалить всё из корзины насовсем?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Очистить корзину", role: .destructive) {
                withAnimation(DS.Motion.move) {
                    for item in items { modelContext.delete(item) }
                    try? modelContext.save()
                }
            }
            Button("Отмена", role: .cancel) {}
        }
        .onAppear { TaskTrash.purgeExpired(in: modelContext) }
    }
}

// MARK: - Шаблоны задач

enum TemplatePalette {
    static var colors: [Color] { [DS.blue, DS.purple, DS.pink, DS.green, DS.yellow, DS.red] }
    static func color(_ index: Int) -> Color { colors[abs(index) % colors.count] }
}

struct TaskTemplatesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskTemplate.createdAt) private var templates: [TaskTemplate]
    @State private var creating = false
    @State private var editing: TaskTemplate?
    @State private var applying: TaskTemplate?

    private func meta(_ t: TaskTemplate) -> String {
        var parts: [String] = []
        if t.hasTime { parts.append(String(format: "в %02d:%02d", t.timeMinutes / 60, t.timeMinutes % 60)) }
        if !t.subtaskTitles.isEmpty { parts.append("\(t.subtaskTitles.count) в чек-листе") }
        if t.priority > 0, let p = TaskPriority(rawValue: t.priority) { parts.append(p.title.lowercased() + " приоритет") }
        return parts.isEmpty ? "Одна задача" : parts.joined(separator: " · ")
    }

    var body: some View {
        SetScreen(title: "Шаблоны задач") {
            if templates.isEmpty {
                VStack(spacing: DS.s16) {
                    EmptyHint(systemImage: "doc.on.doc", text: "Шаблон нужен для задачи, которая повторяется нерегулярно: собрать чемодан, подготовить встречу, уборка перед гостями.")
                    PillButton(title: "Создать шаблон", systemImage: "plus", prominent: true) { creating = true }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
            } else {
                ForEach(Array(templates.enumerated()), id: \.element.id) { index, t in
                    HStack(spacing: DS.s12) {
                        Button { applying = t } label: {
                            HStack(spacing: DS.s12) {
                                Image(systemName: t.hasTime ? "clock" : "doc.on.doc")
                                    .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .background(LinearGradient(colors: [TemplatePalette.color(t.colorIndex), TemplatePalette.color(t.colorIndex).opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                                in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(t.title).font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(2).multilineTextAlignment(.leading)
                                    Text(meta(t)).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(2).multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        Menu {
                            Button("Применить", systemImage: "play") { applying = t }
                            Button("Изменить", systemImage: "pencil") { editing = t }
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                withAnimation(DS.Motion.move) { modelContext.delete(t); try? modelContext.save() }
                            }
                        } label: {
                            Image(systemName: "ellipsis").foregroundStyle(DS.inkSoft).frame(width: 36, height: 44)
                        }
                    }
                    .card()
                    .appear(index)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { creating = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $creating) { TemplateEditorSheet(template: nil) }
        .sheet(item: $editing) { TemplateEditorSheet(template: $0) }
        .sheet(item: $applying) { ApplyTemplateSheet(template: $0) }
    }
}

struct TemplateEditorSheet: View {
    var template: TaskTemplate?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title: String
    @State private var notes: String
    @State private var colorIndex: Int
    @State private var hasTime: Bool
    @State private var time: Date
    @State private var priority: Int
    @State private var items: String

    init(template: TaskTemplate?) {
        self.template = template
        _title = State(initialValue: template?.title ?? "")
        _notes = State(initialValue: template?.notes ?? "")
        _colorIndex = State(initialValue: template?.colorIndex ?? 0)
        _hasTime = State(initialValue: template?.hasTime ?? false)
        _priority = State(initialValue: template?.priority ?? 0)
        _items = State(initialValue: (template?.subtaskTitles ?? []).joined(separator: "\n"))
        let minutes = template?.timeMinutes ?? 540
        _time = State(initialValue: Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название", text: $title)
                    TextField("Заметка", text: $notes, axis: .vertical).lineLimit(1...4)
                }
                Section("Цвет") {
                    HStack(spacing: 14) {
                        ForEach(0..<TemplatePalette.colors.count, id: \.self) { i in
                            Button { withAnimation(DS.Motion.tap) { colorIndex = i } } label: {
                                Circle().fill(TemplatePalette.color(i)).frame(width: 30, height: 30)
                                    .overlay(Circle().strokeBorder(DS.ink, lineWidth: colorIndex == i ? 2.5 : 0).padding(-4))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    Toggle("Указать время", isOn: $hasTime)
                    if hasTime { DatePicker("Время", selection: $time, displayedComponents: .hourAndMinute) }
                    Picker("Приоритет", selection: $priority) {
                        ForEach(TaskPriority.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                }
                Section("Чек-лист") {
                    TextField("Каждый пункт с новой строки", text: $items, axis: .vertical).lineLimit(2...10)
                }
            }
            .glassForm()
            .navigationTitle(template == nil ? "Новый шаблон" : "Шаблон")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        let model = template ?? TaskTemplate()
        model.title = title.trimmingCharacters(in: .whitespaces)
        model.notes = notes
        model.colorIndex = colorIndex
        model.hasTime = hasTime
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        model.timeMinutes = (c.hour ?? 9) * 60 + (c.minute ?? 0)
        model.priority = priority
        model.subtaskTitles = items.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if template == nil { modelContext.insert(model) }
        try? modelContext.save()
        dismiss()
    }
}

struct ApplyTemplateSheet: View {
    let template: TaskTemplate
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var day = Date.now

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.s16) {
                HStack(spacing: 8) {
                    quick("Сегодня", 0)
                    quick("Завтра", 1)
                    quick("Через неделю", 7)
                }
                DatePicker("", selection: $day, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden()
                PillButton(title: "Создать задачу", systemImage: "plus", prominent: true) {
                    template.apply(to: day, in: modelContext)
                    FlightCenter.shared.fire("Задача создана", icon: "checkmark")
                    dismiss()
                }
            }
            .padding(DS.s16)
            .navigationTitle(template.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
            .warmScreen()
        }
        .presentationDetents([.large])
    }

    private func quick(_ title: String, _ offset: Int) -> some View {
        let target = Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
        let selected = Calendar.current.isDate(day, inSameDayAs: target)
        return Button { withAnimation(DS.Motion.tap) { day = target } } label: {
            Text(title).font(.system(.footnote, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                .foregroundStyle(selected ? DS.bg : DS.ink)
                .background(selected ? DS.ink : DS.surfaceHigh, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Статистика задач

struct TaskStatsView: View {
    @Query private var tasks: [TaskItem]

    enum StatSpan: String, CaseIterable, Hashable {
        case week = "Неделя", month = "Месяц", all = "Всё время"
    }
    struct Bucket: Identifiable {
        let id: Int
        let label: String
        let value: Int
    }
    struct Completion {
        let at: Date
        let list: String
    }

    @State private var span: StatSpan = .week

    private var cal: Calendar { Calendar.current }

    private func day(_ offset: Int) -> Date {
        cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: .now)) ?? .now
    }

    private func completions() -> [Completion] {
        var result: [Completion] = []
        for t in tasks where t.parentTask == nil && t.status.group == .complete && !t.wontDo {
            let logged = t.activityEntries.last { $0.text == "Выполнена" }?.date
            guard let at = logged ?? t.date else { continue }
            result.append(Completion(at: at, list: t.listName))
        }
        return result
    }

    private func spanStart() -> Date? {
        switch span {
        case .week: return day(-6)
        case .month: return day(-29)
        case .all: return nil
        }
    }

    private func rate() -> Double {
        var planned = 0
        var finished = 0
        let end = day(1)
        let start = spanStart()
        for t in tasks where t.parentTask == nil && !t.wontDo {
            guard let d = t.date else { continue }
            if let start, d < start { continue }
            if d >= end { continue }
            planned += 1
            if t.status.group == .complete { finished += 1 }
        }
        return planned == 0 ? 0 : Double(finished) / Double(planned)
    }

    private func streak(_ days: Set<Date>) -> Int {
        var d = day(0)
        if !days.contains(d) { d = day(-1) }
        var n = 0
        while days.contains(d) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d) ?? d.addingTimeInterval(-86400)
        }
        return n
    }

    private func record(_ days: Set<Date>) -> Int {
        var best = 0
        var run = 0
        var prev: Date?
        for d in days.sorted() {
            if let p = prev, cal.date(byAdding: .day, value: 1, to: p) == d { run += 1 } else { run = 1 }
            best = max(best, run)
            prev = d
        }
        return best
    }

    private func spanDays(_ all: [Completion]) -> Int {
        switch span {
        case .week: return 7
        case .month: return 30
        case .all:
            guard let first = all.map({ $0.at }).min() else { return 1 }
            return max(1, (cal.dateComponents([.day], from: cal.startOfDay(for: first), to: day(0)).day ?? 0) + 1)
        }
    }

    private func buckets(all: [Completion], inSpan: [Completion]) -> [Bucket] {
        let ru = Locale(identifier: "ru_RU")
        var perDay: [Date: Int] = [:]
        for c in inSpan { perDay[cal.startOfDay(for: c.at), default: 0] += 1 }
        var result: [Bucket] = []
        switch span {
        case .week:
            for i in 0..<7 {
                let d = day(i - 6)
                result.append(Bucket(id: i, label: d.formatted(.dateTime.weekday(.abbreviated).locale(ru)).capitalized, value: perDay[d] ?? 0))
            }
        case .month:
            for i in 0..<30 {
                let d = day(i - 29)
                let show = i % 5 == 4 || i == 0
                result.append(Bucket(id: i, label: show ? "\(cal.component(.day, from: d))" : "", value: perDay[d] ?? 0))
            }
        case .all:
            for i in 0..<12 {
                let start = day(-7 * (11 - i) - 6)
                let end = cal.date(byAdding: .day, value: 7, to: start) ?? start
                let n = all.filter { $0.at >= start && $0.at < end }.count
                let show = i % 3 == 2 || i == 0
                let label = String(format: "%d.%02d", cal.component(.day, from: start), cal.component(.month, from: start))
                result.append(Bucket(id: i, label: show ? label : "", value: n))
            }
        }
        return result
    }

    private func dayParts(_ items: [Completion]) -> [(String, String, Int)] {
        var morning = 0
        var noon = 0
        var evening = 0
        for c in items {
            let h = cal.component(.hour, from: c.at)
            if h >= 5 && h < 12 { morning += 1 } else if h >= 12 && h < 18 { noon += 1 } else { evening += 1 }
        }
        return [("Утро", "sunrise.fill", morning), ("День", "sun.max.fill", noon), ("Вечер", "moon.stars.fill", evening)]
    }

    private func topLists(_ items: [Completion]) -> [(String, Int)] {
        var counts: [String: Int] = [:]
        for c in items { counts[c.list, default: 0] += 1 }
        let sorted = counts.sorted { $0.value > $1.value }
        return sorted.prefix(4).map { ($0.key, $0.value) }
    }

    var body: some View {
        let all = completions()
        let start = spanStart()
        let inSpan: [Completion] = start == nil ? all : all.filter { $0.at >= (start ?? .distantPast) }
        let days = Set(all.map { cal.startOfDay(for: $0.at) })
        let bars = buckets(all: all, inSpan: inSpan)
        let maxBar = max(1, bars.map { $0.value }.max() ?? 1)
        let parts = dayParts(inSpan)
        let partsTotal = max(1, parts.reduce(0) { $0 + $1.2 })
        let lists = topLists(inSpan)
        let done = inSpan.count
        let successRate = rate()
        let activeDays = Set(inSpan.map { cal.startOfDay(for: $0.at) }).count

        SetScreen(title: "Статистика") {
            AuroraSegmented(selection: $span, items: StatSpan.allCases.map { ($0, $0.rawValue) })

            AuroraHero(gamma: .tasks, caption: "Выполнено", value: "\(done)",
                       subtitle: "Серия \(streak(days)) дн. · рекорд \(record(days)) дн.", progress: successRate, icon: "checkmark.seal")

            HStack(spacing: 0) {
                miniStat("\(activeDays)", "Активных дней")
                miniStat(String(format: "%.1f", Double(done) / Double(spanDays(all))), "В день")
                miniStat("\(Int((successRate * 100).rounded()))%", "Выполнение")
            }
            .card()

            VStack(alignment: .leading, spacing: DS.s12) {
                Text("ДИНАМИКА").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                HStack(alignment: .bottom, spacing: span == .month ? 3 : 8) {
                    ForEach(bars) { b in
                        VStack(spacing: 6) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(b.id == bars.count - 1 ? DS.accent : DS.accent.opacity(0.35))
                                .frame(height: max(4, 110 * CGFloat(b.value) / CGFloat(maxBar)))
                            Text(b.label).font(.system(size: 10, weight: .medium)).foregroundStyle(DS.inkSoft)
                                .lineLimit(1).fixedSize().frame(height: 12)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 140)
                .animation(DS.Motion.move, value: span)
            }
            .card()

            VStack(alignment: .leading, spacing: DS.s12) {
                Text("КОГДА ВЫ УСПЕВАЕТЕ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                HStack(spacing: DS.s12) {
                    ForEach(parts, id: \.0) { part in
                        VStack(spacing: 6) {
                            Image(systemName: part.1).font(.system(size: 22)).symbolRenderingMode(.palette)
                                .foregroundStyle(part.1.hasPrefix("moon") ? DS.purple : DS.yellow, DS.yellow)
                            Text("\(Int((Double(part.2) / Double(partsTotal) * 100).rounded()))%").font(DS.number(24)).foregroundStyle(DS.ink)
                            Text("\(part.0) · \(part.2)").font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .card()

            if !lists.isEmpty {
                VStack(alignment: .leading, spacing: DS.s12) {
                    Text("ПО СПИСКАМ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    ForEach(lists, id: \.0) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.0).font(.subheadline.weight(.medium)).foregroundStyle(DS.ink)
                                Spacer()
                                Text("\(item.1)").font(.subheadline).foregroundStyle(DS.inkSoft)
                            }
                            GeometryReader { geo in
                                Capsule().fill(DS.accent.opacity(0.18))
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(DS.accent).frame(width: geo.size.width * CGFloat(item.1) / CGFloat(max(1, lists.first?.1 ?? 1)))
                                    }
                            }
                            .frame(height: 6)
                        }
                    }
                }
                .card()
            }
        }
    }

    private func miniStat(_ value: String, _ title: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(DS.number(26)).foregroundStyle(DS.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}
