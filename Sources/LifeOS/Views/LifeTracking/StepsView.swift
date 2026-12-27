import SwiftUI
import CoreMotion
import SwiftData

@MainActor
final class StepsStore: ObservableObject {
    struct Day: Identifiable {
        let id: Date
        let steps: Int
        let distance: Double
    }

    @Published var days: [Day] = []
    @Published var available = CMPedometer.isStepCountingAvailable()
    @Published var denied = false
    @Published var loaded = false
    private let pedometer = CMPedometer()

    func load() async {
        guard CMPedometer.isStepCountingAvailable() else { available = false; loaded = true; return }
        let status = CMPedometer.authorizationStatus()
        if status == .denied || status == .restricted { denied = true; loaded = true; return }
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        var result: [Day] = []
        for off in (0..<7).reversed() {
            guard let start = cal.date(byAdding: .day, value: -off, to: today),
                  let end = cal.date(byAdding: .day, value: 1, to: start) else { continue }
            let data = await query(from: start, to: min(end, .now))
            result.append(Day(id: start, steps: data?.numberOfSteps.intValue ?? 0, distance: data?.distance?.doubleValue ?? 0))
        }
        days = result
        if CMPedometer.authorizationStatus() == .denied { denied = true }
        loaded = true
    }

    private func query(from: Date, to: Date) async -> CMPedometerData? {
        await withCheckedContinuation { cont in
            pedometer.queryPedometerData(from: from, to: to) { data, _ in
                cont.resume(returning: data)
            }
        }
    }
}

/// «Шаги»: цель на день, неделя столбиками, дистанция.
struct StepsView: View {
    @AppStorage("stepsGoal") private var goal = 10000
    @StateObject private var store = StepsStore()
    @Environment(\.modelContext) private var modelContext
    @Query private var history: [StepDay]

    private var today: Int { store.days.last?.steps ?? 0 }
    private var distanceKm: Double { (store.days.last?.distance ?? 0) / 1000 }
    private var streak: Int {
        var n = 0
        for d in store.days.reversed() {
            if d.steps >= goal { n += 1 } else if d.id == store.days.last?.id { continue } else { break }
        }
        return n
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Шаги", subtitle: "Цель \(goal) в день")

                if !store.available {
                    EmptyHint(systemImage: "figure.walk", text: "На этом устройстве нет счётчика шагов. Откроется на iPhone.").card()
                } else if store.denied {
                    VStack(spacing: DS.s12) {
                        EmptyHint(systemImage: "lock", text: "Нет доступа к движению и фитнесу. Разреши его в Настройках iPhone.")
                        Button("Открыть настройки") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                        .buttonStyle(PressStyle())
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(DS.accent)
                    }
                    .card()
                } else {
                    AuroraHero(
                        gamma: .energy,
                        caption: "Сегодня",
                        value: "\(today)",
                        subtitle: today >= goal ? "Цель выполнена" : "Осталось \(max(0, goal - today))",
                        progress: goal > 0 ? min(1, Double(today) / Double(goal)) : 0,
                        icon: "figure.walk"
                    )
                    .appear(0)

                    HStack(spacing: DS.s12) {
                        stat("Дистанция", String(format: "%.1f км", distanceKm), "map")
                        stat("Серия", "\(streak) \(PetStore.plural(streak, "день", "дня", "дней"))", "flame")
                    }

                    SectionHeader("Неделя")
                    weekChart.card()

                    NavigationLink {
                        StepsAwardsView()
                    } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "rosette").font(.title3).foregroundStyle(DS.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Награды и рекорды").font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
                                Text("Серии, километры, лучший день").font(.caption).foregroundStyle(DS.inkSoft)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(DS.inkSoft)
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())

                    NavigationLink {
                        WalksView()
                    } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "map").font(.title3).foregroundStyle(DS.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Прогулки").font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
                                Text("Запись маршрута на карте").font(.caption).foregroundStyle(DS.inkSoft)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(DS.inkSoft)
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())
                }

                Stepper("Цель: \(goal)", value: $goal, in: 3000...30000, step: 500)
                    .foregroundStyle(DS.ink)
                    .card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await store.load()
            record(store.days)
        }
    }

    /// Копит итоги дней, чтобы награды считались по всей истории, а не только за неделю.
    private func record(_ days: [StepsStore.Day]) {
        for day in days where day.steps > 0 {
            let key = DiaryEntry.key(for: day.id)
            if let existing = history.first(where: { $0.dayKey == key }) {
                if day.steps > existing.steps { existing.steps = day.steps; existing.distance = day.distance }
            } else {
                let row = StepDay()
                row.dayKey = key; row.date = day.id; row.steps = day.steps; row.distance = day.distance
                modelContext.insert(row)
            }
        }
    }

    private func stat(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(DS.accent)
            Text(value).font(DS.title(20)).foregroundStyle(DS.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.footnote).foregroundStyle(DS.inkSoft)
        }
        .card()
    }

    private var weekChart: some View {
        let maxValue = max(goal, store.days.map(\.steps).max() ?? 0)
        let letters = ["В", "П", "В", "С", "Ч", "П", "С"]
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(store.days.enumerated()), id: \.element.id) { index, day in
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(day.steps >= goal ? DS.lime : DS.accent.opacity(0.4))
                        .frame(height: max(6, CGFloat(day.steps) / CGFloat(maxValue) * 100))
                    Text(letters[Calendar.current.component(.weekday, from: day.id) - 1])
                        .font(.caption2.weight(index == store.days.count - 1 ? .bold : .regular))
                        .foregroundStyle(index == store.days.count - 1 ? DS.ink : DS.inkSoft)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 124, alignment: .bottom)
    }
}
