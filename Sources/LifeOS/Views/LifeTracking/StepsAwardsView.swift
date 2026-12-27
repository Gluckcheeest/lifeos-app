import SwiftUI
import SwiftData

/// Награды и рекорды по шагам. Считаются по накопленной истории дней.
struct StepsAwardsView: View {
    @Query(sort: \StepDay.date) private var days: [StepDay]
    @AppStorage("stepsGoal") private var goal = 10000

    struct Badge: Identifiable {
        let id: String
        let title: String
        let hint: String
        let icon: String
        let color: Color
        let value: Double
        let target: Double
        var done: Bool { value >= target }
    }

    private var total: Int { days.reduce(0) { $0 + $1.steps } }
    private var totalKm: Double { days.reduce(0) { $0 + $1.distance } / 1000 }
    private var goalDays: Int { days.filter { $0.steps >= goal }.count }
    private var best: StepDay? { days.max { $0.steps < $1.steps } }

    private var bestStreak: Int {
        var best = 0, run = 0
        var prev: Date?
        for d in days.sorted(by: { $0.date < $1.date }) {
            if d.steps >= goal {
                if let p = prev, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: p), to: Calendar.current.startOfDay(for: d.date)).day == 1 { run += 1 } else { run = 1 }
                prev = d.date
                best = max(best, run)
            } else { run = 0; prev = nil }
        }
        return best
    }

    private var badges: [Badge] {
        [
            Badge(id: "first", title: "Первая цель", hint: "Выполни дневную цель", icon: "flag.fill", color: DS.green, value: Double(goalDays), target: 1),
            Badge(id: "streak3", title: "Три подряд", hint: "3 дня цели подряд", icon: "flame.fill", color: DS.yellow, value: Double(bestStreak), target: 3),
            Badge(id: "streak7", title: "Неделя без пропусков", hint: "7 дней цели подряд", icon: "calendar", color: DS.blue, value: Double(bestStreak), target: 7),
            Badge(id: "streak30", title: "Месяц в ритме", hint: "30 дней цели подряд", icon: "crown.fill", color: DS.purple, value: Double(bestStreak), target: 30),
            Badge(id: "km42", title: "Марафон", hint: "42 км за всё время", icon: "figure.run", color: DS.pink, value: totalKm, target: 42.2),
            Badge(id: "k100", title: "100 тысяч", hint: "100 000 шагов всего", icon: "shoeprints.fill", color: DS.accent, value: Double(total), target: 100_000),
            Badge(id: "k1m", title: "Миллион", hint: "1 000 000 шагов всего", icon: "star.fill", color: DS.lime, value: Double(total), target: 1_000_000),
            Badge(id: "big", title: "Сильный день", hint: "20 000 шагов за день", icon: "bolt.fill", color: DS.red, value: Double(best?.steps ?? 0), target: 20_000)
        ]
    }

    var body: some View {
        let earned = badges.filter(\.done).count
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Награды", subtitle: "Шаги")
                AuroraHero(gamma: .energy, caption: "Получено", value: "\(earned) из \(badges.count)",
                           subtitle: "всего шагов: \(total.formatted(.number.locale(DS.ru)))", progress: Double(earned) / Double(badges.count), icon: "rosette")
                    .appear(0)

                HStack(spacing: DS.s12) {
                    stat("Рекорд дня", best.map { "\($0.steps.formatted(.number.locale(DS.ru)))" } ?? "–", "trophy")
                    stat("Пройдено", String(format: "%.0f км", totalKm), "map")
                    stat("Дней с целью", "\(goalDays)", "checkmark.seal")
                }
                .appear(1)

                SectionHeader("Награды")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(Array(badges.enumerated()), id: \.element.id) { i, b in tile(b).appear(i + 2) }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func stat(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(DS.accent)
            Text(value).font(DS.title(18)).foregroundStyle(DS.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 12)
    }

    private func tile(_ b: Badge) -> some View {
        let progress = min(1, b.value / b.target)
        return VStack(spacing: 10) {
            ZStack {
                Circle().stroke(b.color.opacity(0.18), lineWidth: 6)
                Circle().trim(from: 0, to: max(0.02, progress))
                    .stroke(b.color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: b.icon).font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(b.done ? b.color : DS.inkSoft.opacity(0.6))
            }
            .frame(width: 72, height: 72)
            Text(b.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink).multilineTextAlignment(.center).lineLimit(2)
            Text(b.done ? "Получено" : "\(Int((progress * 100).rounded()))%").font(.caption).foregroundStyle(b.done ? b.color : DS.inkSoft)
            Text(b.hint).font(.caption2).foregroundStyle(DS.inkSoft).multilineTextAlignment(.center).lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 12)
        .opacity(b.done ? 1 : 0.85)
    }
}
