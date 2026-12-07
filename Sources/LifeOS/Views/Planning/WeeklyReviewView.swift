import SwiftUI
import SwiftData
import Charts

/// Недельный обзор: задачи, привычки, цели и что перенести.
struct WeeklyReviewView: View {
    @Query private var tasks: [TaskItem]
    @Query private var habitDays: [HabitDay]
    @Query private var goals: [Goal]
    @Environment(\.modelContext) private var modelContext
    @State private var weekOffset = 0

    private var cal: Calendar { var c = Calendar.current; c.firstWeekday = 2; return c }
    private var start: Date {
        let base = cal.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return cal.date(byAdding: .weekOfYear, value: weekOffset, to: base) ?? base
    }
    private var weekDays: [Date] { (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) } }
    private var end: Date { cal.date(byAdding: .day, value: 7, to: start) ?? start }

    private var weekTasks: [TaskItem] { tasks.filter { $0.parentTask == nil && ($0.date.map { $0 >= start && $0 < end } ?? false) } }
    private var done: [TaskItem] { weekTasks.filter { $0.status.group == .complete } }
    private var open: [TaskItem] { weekTasks.filter { $0.status.group != .complete } }

    private func habitScore(_ d: Date) -> Int {
        guard let h = habitDays.first(where: { cal.isDate($0.date, inSameDayAs: d) }) else { return 0 }
        return HabitDay.items.filter { h[keyPath: $0.keyPath] }.count
    }
    private var habitTotal: Int { weekDays.reduce(0) { $0 + habitScore($1) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        twoTone("Обзор недели").font(DS.title(26))
                        Text("\(start.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated))) — \(cal.date(byAdding: .day, value: 6, to: start)!.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)))")
                            .font(.subheadline).foregroundStyle(DS.inkSoft)
                    }
                    Spacer()
                    CircleIconButton(systemImage: "chevron.left") { withAnimation(DS.Motion.move) { weekOffset -= 1 } }
                    CircleIconButton(systemImage: "chevron.right") { withAnimation(DS.Motion.move) { weekOffset += 1 } }
                }

                HStack(spacing: DS.s12) {
                    stat("\(done.count)", "сделано", DS.green)
                    stat("\(open.count)", "осталось", DS.accent)
                    stat("\(habitTotal)", "привычек", DS.blue)
                }

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text("ПРИВЫЧКИ ПО ДНЯМ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    Chart(weekDays, id: \.self) { d in
                        BarMark(x: .value("День", d, unit: .day), y: .value("Привычки", habitScore(d)))
                            .foregroundStyle(DS.accentGradient).cornerRadius(5)
                    }
                    .chartYScale(domain: 0...7)
                    .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.locale(DS.ru).weekday(.narrow)) } }
                    .frame(height: 140)
                }
                .card()

                if !open.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        HStack {
                            Text("НЕ УСПЕЛИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                            Spacer()
                            if weekOffset <= 0 {
                                Button("Перенести на сегодня") {
                                    withAnimation { open.forEach { $0.date = .now }; try? modelContext.save() }
                                }
                                .font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.accent)
                            }
                        }
                        ForEach(open) { Text("• " + $0.title).font(.subheadline) }
                    }
                    .card()
                }

                if !done.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text("СДЕЛАНО").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        ForEach(done) {
                            Label($0.title, systemImage: "checkmark.circle.fill").font(.subheadline).foregroundStyle(DS.ink)
                                .symbolRenderingMode(.multicolor)
                        }
                    }
                    .card()
                }

                let focus = goals.filter { $0.isFocus && $0.status.group != .complete }
                if !focus.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text("ЦЕЛИ В ФОКУСЕ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        ForEach(focus) { g in
                            HStack {
                                Text(g.title).font(.subheadline)
                                Spacer()
                                Text("\(Int(g.progress * 100))%").font(DS.number(14)).foregroundStyle(DS.inkSoft)
                            }
                            ProgressView(value: g.progress).tint(DS.green)
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .navigationTitle("Обзор")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stat(_ v: String, _ t: String, _ c: Color) -> some View {
        VStack(spacing: 2) {
            Text(v).font(DS.number(30)).foregroundStyle(.white).contentTransition(.numericText())
            Text(t).font(.caption).foregroundStyle(.white.opacity(0.88))
        }
        .padding(.vertical, DS.s16)
        .frame(maxWidth: .infinity)
        .glowTile(c == DS.green ? .money : (c == DS.blue ? .goals : .tasks), tl: 24, tr: 24, br: 24, bl: 24)
    }
}
