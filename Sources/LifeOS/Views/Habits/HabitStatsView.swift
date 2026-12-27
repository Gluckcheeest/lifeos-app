import SwiftUI
import SwiftData

/// Статистика одной привычки: серии, процент за 30 дней и карта последних недель.
struct HabitStatsView: View {
    @Bindable var habit: CustomHabit
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private var cal: Calendar { Calendar.current }
    private var today: Date { cal.startOfDay(for: .now) }

    private var bestStreak: Int {
        let days = Set(habit.doneKeys).compactMap { key -> Date? in
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.date(from: key)
        }.sorted()
        var best = 0, run = 0
        var prev: Date?
        for d in days {
            if let p = prev, cal.dateComponents([.day], from: p, to: d).day == 1 { run += 1 } else { run = 1 }
            best = max(best, run)
            prev = d
        }
        return best
    }

    private var last30: Int {
        (0..<30).filter { off in
            guard let d = cal.date(byAdding: .day, value: -off, to: today) else { return false }
            return habit.isDone(on: d)
        }.count
    }

    /// Колонки по неделям: в каждой 7 ячеек, начиная с выбранного первого дня недели.
    private var weeks: [[Date?]] {
        let weeksCount = 15
        let weekday = cal.component(.weekday, from: today)
        let back = (weekday - AppPrefs.firstWeekday + 7) % 7
        guard let thisStart = cal.date(byAdding: .day, value: -back, to: today),
              let start = cal.date(byAdding: .day, value: -7 * (weeksCount - 1), to: thisStart) else { return [] }
        return (0..<weeksCount).map { w in
            (0..<7).map { d -> Date? in
                let date = cal.date(byAdding: .day, value: w * 7 + d, to: start)
                guard let date, date <= today else { return nil }
                return date
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s16) {
                    HStack(spacing: DS.s12) {
                        Image(systemName: habit.icon)
                            .font(.system(size: 22, weight: .semibold))
                            .frame(width: 52, height: 52)
                            .background(DS.surfaceHigh, in: Circle())
                            .foregroundStyle(DS.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.title).font(DS.title(22)).foregroundStyle(DS.ink)
                            if !habit.quote.isEmpty { Text(habit.quote).font(.footnote).foregroundStyle(DS.inkSoft) }
                        }
                        Spacer(minLength: 0)
                    }
                    .card()

                    HStack(spacing: DS.s12) {
                        tile("\(habit.streak)", "серия сейчас", DS.accent)
                        tile("\(bestStreak)", "лучшая серия", DS.green)
                        tile("\(Int((Double(last30) / 30 * 100).rounded()))%", "за 30 дней", DS.blue)
                    }

                    VStack(alignment: .leading, spacing: DS.s12) {
                        HStack {
                            Text("Последние недели").font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft)
                            Spacer()
                            Text("всего \(habit.doneKeys.count)").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                        HStack(spacing: 4) {
                            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                                VStack(spacing: 4) {
                                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                                        cell(day)
                                    }
                                }
                            }
                        }
                        Text("Нажми на день, чтобы поставить или снять отметку.")
                            .font(.caption).foregroundStyle(DS.inkSoft)
                    }
                    .card()
                }
                .padding(DS.s16)
            }
            .warmScreen()
            .navigationTitle("Статистика")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private func tile(_ value: String, _ caption: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value).font(DS.number(28)).foregroundStyle(DS.ink)
            Text(caption).font(.caption).foregroundStyle(DS.inkSoft).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, DS.s16)
        .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
    }

    @ViewBuilder
    private func cell(_ day: Date?) -> some View {
        if let day {
            let done = habit.isDone(on: day)
            Button {
                withAnimation(DS.Motion.tap) { habit.toggle(on: day) }
                try? modelContext.save()
            } label: {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(done ? DS.green : DS.surfaceHigh)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(day == today ? DS.ink : .clear, lineWidth: 1.2))
            }
            .buttonStyle(.plain)
        } else {
            Color.clear.aspectRatio(1, contentMode: .fit)
        }
    }
}
