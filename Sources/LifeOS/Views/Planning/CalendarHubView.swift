import SwiftUI
import SwiftData

/// «Календарь» с видами: список, год, месяц, неделя, 3 дня, день.
struct MonthCalendarView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case list = "Список", year = "Год", month = "Месяц", week = "Неделя", three = "3 дня", day = "День"
        var id: String { rawValue }
    }

    @AppStorage("calendarMode") private var modeRaw = Mode.month.rawValue
    @State private var anchor = Calendar.current.startOfDay(for: .now)

    private var mode: Mode { Mode(rawValue: modeRaw) ?? .month }

    var body: some View {
        VStack(spacing: DS.s8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Mode.allCases) { m in
                        Button {
                            withAnimation(DS.Motion.tap) { modeRaw = m.rawValue }
                        } label: {
                            Text(m.rawValue)
                                .font(.system(.footnote, weight: .semibold))
                                .padding(.horizontal, 14).padding(.vertical, 9)
                                .foregroundStyle(mode == m ? DS.bg : DS.ink)
                                .background(mode == m ? DS.ink : DS.surfaceHigh, in: Capsule())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, DS.s16)
            }
            .sensoryFeedback(.selection, trigger: modeRaw)

            switch mode {
            case .list: CalendarListPane()
            case .year: CalendarYearPane(anchor: $anchor) { picked in
                anchor = picked
                withAnimation(DS.Motion.tap) { modeRaw = Mode.month.rawValue }
            }
            case .month: CalendarMonthPane(anchor: $anchor)
            case .week: CalendarColumnsPane(anchor: $anchor, count: 7, weekAligned: true)
            case .three: CalendarColumnsPane(anchor: $anchor, count: 3, weekAligned: false)
            case .day: CalendarColumnsPane(anchor: $anchor, count: 1, weekAligned: false)
            }
        }
        .navigationTitle("Календарь")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: TaskItem.self) { TaskEditView(task: $0) }
    }
}

private func mondayCalendar() -> Calendar {
    var c = Calendar.current
    c.firstWeekday = AppPrefs.firstWeekday
    return c
}

private func dayTitle(_ d: Date) -> String {
    let cal = Calendar.current
    let start = cal.startOfDay(for: .now)
    let text = d.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).capitalized
    if cal.isDate(d, inSameDayAs: start) { return "Сегодня · " + text }
    if cal.isDateInTomorrow(d) { return "Завтра · " + text }
    if d < start { return "Просрочено · " + text }
    return text
}

// MARK: - Список

struct CalendarListPane: View {
    @Query(sort: \TaskItem.date) private var tasks: [TaskItem]
    @State private var tick = 0

    private var groups: [(day: Date, items: [TaskItem])] {
        let cal = Calendar.current
        let open = tasks.filter { $0.parentTask == nil && $0.date != nil && $0.status.group != .complete }
        let dict = Dictionary(grouping: open) { cal.startOfDay(for: $0.date ?? .now) }
        return dict.keys.sorted().map { (day: $0, items: dict[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.s16) {
                if groups.isEmpty {
                    EmptyHint(systemImage: "calendar", text: "Нет задач со сроком. Добавь дату в карточке задачи.")
                        .card()
                }
                ForEach(groups, id: \.day) { group in
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(dayTitle(group.day))
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(group.day < Calendar.current.startOfDay(for: .now) ? DS.red : DS.inkSoft)
                        VStack(spacing: 0) {
                            ForEach(group.items) { task in
                                TaskLine(task: task) { tick += 1 }
                                if task.id != group.items.last?.id { Divider().overlay(DS.line) }
                            }
                        }
                        .padding(.horizontal, DS.s16)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
    }
}

// MARK: - Год

struct CalendarYearPane: View {
    @Binding var anchor: Date
    var onPick: (Date) -> Void
    @Query private var tasks: [TaskItem]

    private var cal: Calendar { mondayCalendar() }
    private var year: Int { cal.component(.year, from: anchor) }

    private var busyDays: Set<Date> {
        var set = Set<Date>()
        for t in tasks where t.parentTask == nil {
            if let d = t.date { set.insert(cal.startOfDay(for: d)) }
        }
        return set
    }

    private func monthStart(_ m: Int) -> Date {
        cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? anchor
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack {
                    Text(String(year)).font(DS.title(30))
                    Spacer()
                    CircleIconButton(systemImage: "chevron.left") { shift(-1) }
                    CircleIconButton(systemImage: "chevron.right") { shift(1) }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3), spacing: 16) {
                    ForEach(1...12, id: \.self) { m in
                        Button { onPick(monthStart(m)) } label: { miniMonth(m) }
                            .buttonStyle(PressStyle())
                    }
                }
                .card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
    }

    private func shift(_ n: Int) {
        withAnimation(DS.Motion.move) { anchor = cal.date(byAdding: .year, value: n, to: anchor) ?? anchor }
    }

    private func miniMonth(_ m: Int) -> some View {
        let first = monthStart(m)
        let range = cal.range(of: .day, in: .month, for: first) ?? 1..<31
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let busy = busyDays
        let name = first.formatted(.dateTime.locale(DS.ru).month(.abbreviated)).capitalized
        let isCurrent = cal.isDate(first, equalTo: .now, toGranularity: .month)
        return VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(.system(.footnote, weight: .bold))
                .foregroundStyle(isCurrent ? DS.accent : DS.ink)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 11) }
                ForEach(Array(range), id: \.self) { day in
                    let date = cal.date(byAdding: .day, value: day - 1, to: first) ?? first
                    let has = busy.contains(cal.startOfDay(for: date))
                    let today = cal.isDateInToday(date)
                    Text("\(day)")
                        .font(.system(size: 8, weight: has || today ? .bold : .regular))
                        .foregroundStyle(today ? DS.accent : (has ? DS.ink : DS.inkSoft))
                        .frame(maxWidth: .infinity, minHeight: 11)
                        .background(has ? DS.accent.opacity(0.22) : .clear, in: Circle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - Неделя / 3 дня / День

struct CalendarColumnsPane: View {
    @Binding var anchor: Date
    let count: Int
    let weekAligned: Bool
    @Query(sort: \TaskItem.date) private var tasks: [TaskItem]

    private var cal: Calendar { mondayCalendar() }

    private var start: Date {
        let base = cal.startOfDay(for: anchor)
        if weekAligned { return cal.dateInterval(of: .weekOfYear, for: base)?.start ?? base }
        return base
    }

    private var days: [Date] {
        (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private func dayTasks(_ d: Date) -> [TaskItem] {
        tasks.filter { $0.parentTask == nil && $0.date.map { cal.isDate($0, inSameDayAs: d) } == true }
            .sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
    }

    private var rangeTitle: String {
        guard let first = days.first, let last = days.last else { return "" }
        if count == 1 { return first.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).capitalized }
        let a = first.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated))
        let b = last.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated))
        return "\(a) – \(b)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                HStack {
                    Text(rangeTitle).font(DS.title(22)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Button("Сегодня") { withAnimation(DS.Motion.move) { anchor = .now } }
                        .font(.system(.footnote, weight: .semibold))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(DS.surfaceHigh, in: Capsule())
                        .foregroundStyle(DS.ink)
                    CircleIconButton(systemImage: "chevron.left") { shift(-1) }
                    CircleIconButton(systemImage: "chevron.right") { shift(1) }
                }
                if count == 1, let day = days.first {
                    dayTimeline(day)
                } else {
                    HStack(alignment: .top, spacing: 6) {
                        ForEach(days, id: \.self) { d in column(d) }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
    }

    private func shift(_ n: Int) {
        let step = weekAligned ? 7 : count
        withAnimation(DS.Motion.move) { anchor = cal.date(byAdding: .day, value: n * step, to: anchor) ?? anchor }
    }

    private func chipColor(_ t: TaskItem) -> Color {
        if t.status.group == .complete { return DS.green }
        switch t.priority {
        case 3: return DS.red
        case 2: return DS.yellow
        default: return DS.accent
        }
    }

    private func chip(_ t: TaskItem, showTime: Bool) -> some View {
        NavigationLink(value: t) {
            VStack(alignment: .leading, spacing: 1) {
                if showTime, t.hasTime, let d = t.date {
                    Text(d.formatted(date: .omitted, time: .shortened)).font(.system(size: 9, weight: .semibold))
                }
                Text(t.title)
                    .font(count == 1 ? .footnote : .system(size: 11, weight: .medium))
                    .lineLimit(count == 1 ? 3 : 4)
                    .strikethrough(t.status.group == .complete)
            }
            .foregroundStyle(DS.ink)
            .padding(.horizontal, 6).padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(chipColor(t).opacity(0.2), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func column(_ d: Date) -> some View {
        let today = cal.isDateInToday(d)
        let items = dayTasks(d)
        return VStack(spacing: 6) {
            VStack(spacing: 2) {
                Text(d.formatted(.dateTime.locale(DS.ru).weekday(.abbreviated)).capitalized)
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(DS.inkSoft)
                Text("\(cal.component(.day, from: d))")
                    .font(DS.number(count == 7 ? 15 : 20))
                    .foregroundStyle(today ? DS.onLime : DS.ink)
                    .frame(width: 30, height: 30)
                    .background(today ? DS.lime : .clear, in: Circle())
            }
            ForEach(items) { t in chip(t, showTime: true) }
            if items.isEmpty { Color.clear.frame(height: 40) }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.vertical, 6)
        .background(DS.surface.opacity(today ? 1 : 0.6), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
    }

    private func dayTimeline(_ d: Date) -> some View {
        let items = dayTasks(d)
        let allDay = items.filter { !$0.hasTime }
        let timed = items.filter { $0.hasTime }
        return VStack(alignment: .leading, spacing: DS.s8) {
            if !allDay.isEmpty {
                Text("ВЕСЬ ДЕНЬ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                ForEach(allDay) { chip($0, showTime: false) }
            }
            if items.isEmpty {
                EmptyHint(systemImage: "calendar", text: "На этот день задач нет")
                    .card()
            }
            VStack(spacing: 0) {
                ForEach(6..<24, id: \.self) { hour in
                    let inHour = timed.filter { cal.component(.hour, from: $0.date ?? d) == hour || (hour == 6 && cal.component(.hour, from: $0.date ?? d) < 6) }
                    HStack(alignment: .top, spacing: DS.s8) {
                        Text(String(format: "%02d:00", hour))
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(DS.inkSoft)
                            .frame(width: 42, alignment: .trailing)
                        VStack(spacing: 4) {
                            Divider().overlay(DS.line)
                            ForEach(inHour) { chip($0, showTime: true) }
                        }
                        .frame(minHeight: inHour.isEmpty ? 34 : 0, alignment: .top)
                    }
                }
            }
            .card()
        }
    }
}
