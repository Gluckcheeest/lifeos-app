import SwiftUI
import SwiftData

/// Месячный календарь: точки у дней с задачами, ниже — задачи выбранного дня.
struct CalendarMonthPane: View {
    @Query private var tasks: [TaskItem]
    @Environment(\.modelContext) private var modelContext
    @Binding var anchor: Date
    private var month: Date { cal.date(from: cal.dateComponents([.year, .month], from: anchor)) ?? anchor }
    @State private var selected = Calendar.current.startOfDay(for: .now)
    @State private var tick = 0

    private var cal: Calendar { var c = Calendar.current; c.firstWeekday = 2; return c }

    private var days: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let first = month
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: first) }
    }

    private func dayTasks(_ d: Date) -> [TaskItem] {
        tasks.filter { $0.parentTask == nil && $0.date.map { cal.isDate($0, inSameDayAs: d) } == true }
    }

    private var monthTasks: [TaskItem] {
        tasks.filter { $0.parentTask == nil && ($0.date.map { cal.isDate($0, equalTo: month, toGranularity: .month) } ?? false) }
    }
    private var monthCount: Int { monthTasks.count }
    private var monthDone: Int { monthTasks.filter { $0.status.group == .complete }.count }

    /// Рабочие и выходные дни месяца (пн–пт и сб–вс) и дни без задач.
    private var dayBalance: some View {
        let all = days.compactMap { $0 }
        let work = all.filter { ShiftSchedule.isWork($0, cal: cal) }.count
        let weekend = all.count - work
        let free = all.filter { dayTasks($0).isEmpty }.count
        let today = cal.startOfDay(for: Date())
        let inMonth = cal.isDate(today, equalTo: month, toGranularity: .month)
        let workLeft = all.filter { ShiftSchedule.isWork($0, cal: cal) && $0 >= today }.count
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack(spacing: 0) {
                balanceCell(value: work, title: "рабочих", color: DS.blue)
                balanceCell(value: weekend, title: "выходных", color: DS.pink)
                balanceCell(value: free, title: "без задач", color: DS.green)
            }
            if inMonth {
                Text("До конца месяца рабочих дней: \(workLeft)").font(.footnote).foregroundStyle(DS.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func balanceCell(value: Int, title: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(value)").font(DS.number(28)).foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(DS.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack {
                    twoTone(month.formatted(.dateTime.locale(DS.ru).month(.wide)).capitalized + " " + month.formatted(.dateTime.year())).font(DS.title(26))
                        .contentTransition(.opacity)
                    Spacer()
                    CircleIconButton(systemImage: "chevron.left") { shift(-1) }
                    CircleIconButton(systemImage: "chevron.right") { shift(1) }
                }
                AuroraHero(gamma: .tasks, caption: "Задач в этом месяце", value: "\(monthCount)",
                           subtitle: "выполнено \(monthDone) · осталось \(monthCount - monthDone)",
                           progress: monthCount == 0 ? 0 : Double(monthDone) / Double(monthCount), icon: "calendar")
                    .appear(0)
                VStack(spacing: 10) {
                    HStack {
                        ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) {
                            Text($0).font(.system(.caption, weight: .semibold)).foregroundStyle(DS.inkSoft).frame(maxWidth: .infinity)
                        }
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                        ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                            if let d { cell(d) } else { Color.clear.frame(height: 44) }
                        }
                    }
                }
                .card()

                dayBalance.appear(1)

                let list = dayTasks(selected)
                Text(selected.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).prefix(1).uppercased() + selected.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).dropFirst())
                    .font(DS.title(18))
                    .animation(DS.Motion.tap, value: selected)
                if list.isEmpty {
                    EmptyHint(systemImage: "calendar", text: "На этот день задач нет")
                } else {
                    VStack(spacing: DS.s8) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { index, task in
                            NavigationLink(value: task) { TaskLine(task: task) { tick += 1 }.card(padding: 12) }
                                .buttonStyle(.plain)
                                .appear(index)
                        }
                    }
                    .id(selected)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
    }

    private func cell(_ d: Date) -> some View {
        let isSel = cal.isDate(d, inSameDayAs: selected)
        let isToday = cal.isDateInToday(d)
        let items = dayTasks(d)
        let open = items.filter { $0.status.group != .complete }.count
        return Button {
            withAnimation(DS.Motion.tap) { selected = d }
        } label: {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: d))").font(DS.number(15))
                    .foregroundStyle(isSel ? DS.onLime : (isToday ? DS.accent : (ShiftSchedule.isWork(d, cal: cal) ? DS.ink : DS.pink)))
                Circle().fill(items.isEmpty ? .clear : (open > 0 ? (isSel ? DS.onLime : DS.accent) : DS.green)).frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity).frame(height: 44)
            .background {
                if isSel {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(DS.lime)
                        .shadow(color: DS.lime.opacity(0.4), radius: 8, y: 3)
                } else if isToday {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(DS.accent.opacity(0.6), lineWidth: 1)
                }
            }
            .scaleEffect(isSel ? 1.06 : 1)
            .animation(DS.Motion.tap, value: isSel)
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func shift(_ n: Int) {
        withAnimation(DS.Motion.move) { anchor = cal.date(byAdding: .month, value: n, to: month) ?? month }
    }
}
