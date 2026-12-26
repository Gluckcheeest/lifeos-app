import SwiftUI
import SwiftData

/// «Водный баланс»: вода, чай, кофе и сок с примерным коэффициентом гидратации.
struct WaterView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WaterEntry.date, order: .reverse) private var entries: [WaterEntry]
    @AppStorage("waterGoal") private var goal = 2000
    @AppStorage("waterRemindHours") private var remindHours = 0
    @State private var tick = 0

    private var todayEntries: [WaterEntry] { entries.filter { Calendar.current.isDateInToday($0.date) } }
    private var total: Int { Int(todayEntries.reduce(0) { $0 + $1.effective }.rounded()) }
    private var progress: Double { goal > 0 ? min(1, Double(total) / Double(goal)) : 0 }

    private var week: [(label: String, value: Int)] {
        let cal = Calendar.current
        return (0..<7).reversed().map { off in
            let day = cal.date(byAdding: .day, value: -off, to: .now) ?? .now
            let sum = entries.filter { cal.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.effective }
            let letters = ["В", "П", "В", "С", "Ч", "П", "С"]
            return (letters[cal.component(.weekday, from: day) - 1], Int(sum.rounded()))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Водный баланс", subtitle: "Цель \(goal) мл")

                AuroraHero(
                    gamma: .goals,
                    caption: "Сегодня",
                    value: "\(total) мл",
                    subtitle: total >= goal ? "Цель на день выполнена" : "Осталось \(max(0, goal - total)) мл",
                    progress: progress,
                    icon: "drop.fill"
                )
                .appear(0)

                SectionHeader("Что выпил")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(DrinkKind.allCases) { drink in drinkTile(drink) }
                }

                Text("Тап добавляет порцию, удержание открывает другие объёмы.")
                    .font(.caption).foregroundStyle(DS.inkSoft).padding(.horizontal, 4)

                SectionHeader("Неделя")
                weekChart.card()

                SectionHeader("Сегодня выпито")
                if todayEntries.isEmpty {
                    EmptyHint(systemImage: "drop", text: "Пока ничего. Нажми на напиток выше.").card()
                } else {
                    VStack(spacing: 0) {
                        ForEach(todayEntries) { e in
                            let kind = DrinkKind(rawValue: e.kind) ?? .water
                            HStack(spacing: 12) {
                                Image(systemName: kind.icon).foregroundStyle(DS.blue).frame(width: 28)
                                Text(kind.title).foregroundStyle(DS.ink)
                                Spacer()
                                Text("\(e.amount) мл").foregroundStyle(DS.inkSoft)
                                Text(e.date.formatted(.dateTime.locale(DS.ru).hour().minute())).font(.caption).foregroundStyle(DS.inkSoft)
                            }
                            .padding(.vertical, 12)
                            .contextMenu {
                                Button("Удалить", systemImage: "trash", role: .destructive) {
                                    modelContext.delete(e)
                                    try? modelContext.save()
                                }
                            }
                            if e.id != todayEntries.last?.id { Divider().overlay(DS.line) }
                        }
                    }
                    .padding(.horizontal, DS.s16)
                    .background(GlassSurface())
                }

                settingsCard
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.impact(weight: .light), trigger: tick)
    }

    private func add(_ kind: DrinkKind, _ amount: Int) {
        withAnimation(DS.Motion.move) {
            modelContext.insert(WaterEntry(amount: amount, kind: kind.rawValue))
            try? modelContext.save()
        }
        tick += 1
    }

    private func drinkTile(_ kind: DrinkKind) -> some View {
        Menu {
            ForEach([100, 150, 200, 250, 300, 400, 500], id: \.self) { ml in
                Button("\(ml) мл") { add(kind, ml) }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: kind.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(DS.blue)
                    .frame(width: 44, height: 44)
                    .background(DS.blue.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title).font(.system(.headline)).foregroundStyle(DS.ink)
                    Text("\(kind.defaultAmount) мл").font(.footnote).foregroundStyle(DS.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(GlassSurface(radius: DS.rM))
        } primaryAction: {
            add(kind, kind.defaultAmount)
        }
        .buttonStyle(PressStyle())
    }

    private var weekChart: some View {
        let maxValue = max(goal, week.map(\.value).max() ?? 0)
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(week.enumerated()), id: \.offset) { index, item in
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(item.value >= goal ? DS.blue : DS.blue.opacity(0.35))
                        .frame(height: max(6, CGFloat(item.value) / CGFloat(maxValue) * 90))
                    Text(item.label)
                        .font(.caption2.weight(index == 6 ? .bold : .regular))
                        .foregroundStyle(index == 6 ? DS.ink : DS.inkSoft)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 112, alignment: .bottom)
    }

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Stepper("Цель: \(goal) мл", value: $goal, in: 1000...4500, step: 250)
                .foregroundStyle(DS.ink)
            Divider().overlay(DS.line)
            HStack {
                Text("Напоминания").foregroundStyle(DS.ink)
                Spacer()
                Picker("Напоминания", selection: $remindHours) {
                    Text("Выкл").tag(0)
                    Text("Каждые 2 часа").tag(2)
                    Text("Каждые 3 часа").tag(3)
                    Text("Каждые 4 часа").tag(4)
                }
                .pickerStyle(.menu)
                .onChange(of: remindHours) { _, value in NotificationManager.shared.scheduleWaterReminders(everyHours: value) }
            }
            Text("Коэффициенты примерные: чай — 0,9, сок — 0,85, кофе — 0,8 от объёма.")
                .font(.caption).foregroundStyle(DS.inkSoft)
        }
        .card()
    }
}
