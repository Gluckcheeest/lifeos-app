import SwiftUI
import SwiftData
import Charts

/// «Привычки» — ежедневный чек-ин как в Notion: 7 привычек, настроение
/// (38 состояний в 6 группах), энергия 1–5, прогресс дня, вкладки
/// «Сегодня / Вчера» и история с графиком настроения.
struct HabitsTodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \HabitDay.date, order: .reverse) private var allDays: [HabitDay]

    private enum Tab: String, CaseIterable, Identifiable {
        case today = "Сегодня", yesterday = "Вчера", history = "История"
        var id: String { rawValue }
    }

    @State private var tab: Tab = .today
    @State private var showSettings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Привычки", subtitle: Date.now.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide))) {
                    CircleIconButton(systemImage: "slider.horizontal.3") { showSettings = true }
                }

                AuroraHero(gamma: .habits, caption: "Серия", value: "\(streak)", subtitle: streak == 0 ? "отметь привычки сегодня" : "дней подряд · 50%+ привычек", icon: "flame.fill")
                    .appear(0)
                AuroraSegmented(selection: $tab, items: Tab.allCases.map { ($0, $0.rawValue) })

                switch tab {
                case .today:
                    DayCard(day: day(for: .now))
                    CustomHabitsSection(date: .now)
                case .yesterday:
                    DayCard(day: day(for: Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now))
                    CustomHabitsSection(date: Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now)
                case .history:
                    HabitCharts(days: allDays)
                    HabitHistory(days: allDays)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .warmScreen()
        .sheet(isPresented: $showSettings) { HabitSettingsView() }
        .onAppear { _ = day(for: .now) }
    }

    /// Дней подряд (до сегодня включительно), где выполнено хотя бы 50% привычек.
    private var streak: Int {
        let cal = Calendar.current
        var count = 0
        var date = cal.startOfDay(for: .now)
        // Сегодняшний день без отметок не обрывает серию.
        if let today = allDays.first(where: { $0.dayKey == HabitDay.key(for: date) }), today.progress < 0.5 {
            date = cal.date(byAdding: .day, value: -1, to: date) ?? date
        } else if allDays.first(where: { $0.dayKey == HabitDay.key(for: date) }) == nil {
            date = cal.date(byAdding: .day, value: -1, to: date) ?? date
        }
        while let day = allDays.first(where: { $0.dayKey == HabitDay.key(for: date) }), day.progress >= 0.5 {
            count += 1
            date = cal.date(byAdding: .day, value: -1, to: date) ?? date
        }
        return count
    }

    /// Находит запись дня или создаёт её (в точности как шаблон «Привычки» в Notion).
    private func day(for date: Date) -> HabitDay {
        let key = HabitDay.key(for: date)
        if let existing = allDays.first(where: { $0.dayKey == key }) { return existing }
        let created = HabitDay(date: date)
        modelContext.insert(created)
        try? modelContext.save()
        return created
    }
}

// MARK: - Карточка дня

private struct DayCard: View {
    @Bindable var day: HabitDay
    @Environment(\.modelContext) private var modelContext
    @State private var isPickingMood = false
    @State private var tick = 0

    var body: some View {
        VStack(spacing: DS.s16) {
            HStack(spacing: DS.s16) {
                ZStack {
                    ProgressRing(value: day.progress, lineWidth: 9, color: .white)
                    Text("\(Int(day.progress * 100))%")
                        .font(DS.number(20))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText(value: day.progress))
                        .animation(DS.Motion.move, value: day.progress)
                }
                .frame(width: 84, height: 84)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Прогресс дня")
                        .font(.system(.headline, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("\(HabitDay.items.filter { day[keyPath: $0.keyPath] }.count) из \(HabitDay.items.count) привычек")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
            }
            .padding(DS.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glowTile(.habits, tl: 30, tr: 30, br: 44, bl: 30)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: DS.s12) {
                ForEach(Array(HabitDay.items.enumerated()), id: \.offset) { _, item in
                    HabitTile(title: item.title, icon: item.icon, isOn: day[keyPath: item.keyPath]) {
                        withAnimation(DS.Motion.tap) {
                            day[keyPath: item.keyPath].toggle()
                        }
                        tick += 1
                        try? modelContext.save()
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: tick)

            VStack(alignment: .leading, spacing: DS.s12) {
                Text("Энергия").font(.system(.headline, weight: .semibold))
                HStack(spacing: DS.s8) {
                    ForEach(EnergyLevel.all, id: \.value) { level in
                        Button {
                            withAnimation(DS.Motion.tap) {
                                day.energyLevel = day.energyLevel == level.value ? nil : level.value
                            }
                            try? modelContext.save()
                        } label: {
                            VStack(spacing: 4) {
                                Text(level.emoji).font(.system(size: 24))
                                Text("\(level.value)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(DS.inkSoft)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                day.energyLevel == level.value ? DS.accent.opacity(0.22) : DS.surfaceHigh,
                                in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous)
                            )
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .card()

            VStack(alignment: .leading, spacing: DS.s12) {
                HStack {
                    Text("Настроение").font(.system(.headline, weight: .semibold))
                    Spacer()
                    PillButton(title: day.moods.isEmpty ? "Выбрать" : "Изменить", systemImage: "face.smiling") {
                        isPickingMood = true
                    }
                }
                if day.moods.isEmpty {
                    Text("Как ты сегодня? Выбери одно или несколько состояний.")
                        .font(.subheadline)
                        .foregroundStyle(DS.inkSoft)
                } else {
                    FlowLayout(spacing: 8) {
                        ForEach(day.moods, id: \.self) { name in
                            if let mood = MoodOption.find(name) {
                                Chip(text: mood.label, color: mood.group.color)
                            }
                        }
                    }
                }
            }
            .card()
        }
        .sheet(isPresented: $isPickingMood) {
            MoodPickerSheet(day: day)
                .presentationDetents([.large])
        }
    }
}

private struct HabitTile: View {
    let title: String
    let icon: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isOn ? "checkmark.circle.fill" : icon)
                    .font(.system(size: 20))
                    .foregroundStyle(isOn ? Color.white : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .font(.system(.subheadline, weight: .medium))
                    .foregroundStyle(isOn ? Color.white : DS.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background { tileBackground }
        }
        .buttonStyle(PressStyle())
    }

    @ViewBuilder
    private var tileBackground: some View {
        if isOn {
            GlowBackground(gamma: .habits, corners: RectangleCornerRadii(topLeading: 18, bottomLeading: 18, bottomTrailing: 18, topTrailing: 18))
        } else {
            GlassSurface(radius: 18)
        }
    }
}

// MARK: - Выбор настроения

private struct MoodPickerSheet: View {
    @Bindable var day: HabitDay
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s24) {
                    ForEach(MoodGroup.allCases) { group in
                        VStack(alignment: .leading, spacing: DS.s8) {
                            HStack(spacing: 8) {
                                Circle().fill(group.color).frame(width: 10, height: 10)
                                Text(group.title)
                                    .font(.system(.subheadline, weight: .semibold))
                                    .foregroundStyle(DS.ink)
                            }
                            FlowLayout(spacing: 8) {
                                ForEach(MoodOption.all.filter { $0.group == group }) { mood in
                                    let isOn = day.moods.contains(mood.name)
                                    Button {
                                        withAnimation(DS.Motion.tap) {
                                            if isOn { day.moods.removeAll { $0 == mood.name } }
                                            else { day.moods.append(mood.name) }
                                        }
                                        try? modelContext.save()
                                    } label: {
                                        Chip(text: mood.label, color: group.color, filled: isOn)
                                    }
                                    .buttonStyle(PressStyle())
                                }
                            }
                        }
                    }
                }
                .padding(DS.s16)
            }
            .warmScreen()
            .safeAreaInset(edge: .bottom) {
                DisclosureGroup("Пояснение цветов / категорий") {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(MoodGroup.allCases) { g in
                            HStack(spacing: 8) {
                                Circle().fill(g.color).frame(width: 10, height: 10)
                                Text(g.title).font(.footnote).foregroundStyle(DS.ink)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                }
                .padding(DS.s12)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("Настроение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

// MARK: - История

private struct HabitHistory: View {
    let days: [HabitDay]

    private var last35: [(date: Date, day: HabitDay?)] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (0..<35).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let key = HabitDay.key(for: date)
            return (date, days.first { $0.dayKey == key })
        }
    }

    private var streak: Int {
        var count = 0
        for entry in last35.reversed() {
            if let day = entry.day, day.progress > 0 { count += 1 } else if count == 0 && Calendar.current.isDateInToday(entry.date) { continue } else { break }
        }
        return count
    }

    private var moodSlices: [(group: MoodGroup, count: Int)] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        var counts: [MoodGroup: Int] = [:]
        for day in days where day.date >= cutoff {
            for name in day.moods {
                if let mood = MoodOption.find(name) { counts[mood.group, default: 0] += 1 }
            }
        }
        return MoodGroup.allCases.compactMap { group in
            counts[group].map { (group, $0) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            HStack(spacing: DS.s12) {
                stat(title: "Серия", value: "\(streak)", unit: "дн.")
                stat(title: "Средний прогресс", value: "\(averageProgress)", unit: "%")
            }

            VStack(alignment: .leading, spacing: DS.s12) {
                Text("Последние 5 недель").font(.system(.headline, weight: .semibold))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(Array(last35.enumerated()), id: \.offset) { _, entry in
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(entry.day.map { DS.green.opacity(0.15 + 0.85 * $0.progress) } ?? DS.surfaceHigh)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(
                                Text("\(Calendar.current.component(.day, from: entry.date))")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(DS.ink.opacity(0.55))
                            )
                    }
                }
            }
            .card()

            VStack(alignment: .leading, spacing: DS.s12) {
                Text("Настроение за 30 дней").font(.system(.headline, weight: .semibold))
                if moodSlices.isEmpty {
                    EmptyHint(systemImage: "chart.pie", text: "Отмечай настроение — здесь появится картина месяца.")
                } else {
                    Chart(moodSlices, id: \.group) { slice in
                        SectorMark(angle: .value("Раз", slice.count), innerRadius: .ratio(0.62), angularInset: 2)
                            .foregroundStyle(slice.group.color)
                            .cornerRadius(5)
                    }
                    .frame(height: 200)
                    FlowLayout(spacing: 8) {
                        ForEach(moodSlices, id: \.group) { slice in
                            Chip(text: "\(slice.group.title) · \(slice.count)", color: slice.group.color)
                        }
                    }
                }
            }
            .card()
        }
    }

    private var averageProgress: Int {
        let tracked = last35.compactMap(\.day)
        guard !tracked.isEmpty else { return 0 }
        return Int(tracked.map(\.progress).reduce(0, +) / Double(tracked.count) * 100)
    }

    private func stat(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote).foregroundStyle(DS.inkSoft)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(DS.number(34))
                Text(unit).font(.footnote).foregroundStyle(DS.inkSoft)
            }
        }
        .card()
    }
}

// MARK: - FlowLayout (чипы переносятся по строкам)

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

#Preview {
    NavigationStack { HabitsTodayView() }
        .modelContainer(PreviewData.container)
}

// MARK: - Графики энергии и настроения

private struct HabitCharts: View {
    let days: [HabitDay]

    private struct Point: Identifiable {
        let id = UUID()
        let date: Date
        let value: Double
        let series: String
    }

    private static func moodScore(_ day: HabitDay) -> Double? {
        let scores: [Double] = day.moods.compactMap { name in
            guard let g = MoodOption.find(name)?.group else { return nil }
            switch g {
            case .positive: return 5
            case .focus: return 4
            case .neutral, .physical: return 3
            case .heavy: return 2
            case .negative: return 1
            }
        }
        guard !scores.isEmpty else { return nil }
        return scores.reduce(0, +) / Double(scores.count)
    }

    private var points: [Point] {
        let cal = Calendar.current
        let since = cal.date(byAdding: .day, value: -29, to: .now) ?? .now
        var out: [Point] = []
        for d in days.sorted(by: { $0.date < $1.date }) where d.date >= since {
            if let e = d.energyLevel { out.append(Point(date: d.date, value: Double(e), series: "Энергия")) }
            if let m = Self.moodScore(d) { out.append(Point(date: d.date, value: m, series: "Настроение")) }
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text("Энергия и настроение · 30 дней").font(.system(.headline, weight: .semibold))
            if points.isEmpty {
                Text("Отмечай энергию и настроение — здесь появится график.").font(.footnote).foregroundStyle(DS.inkSoft)
            } else {
                Chart(points) { p in
                    LineMark(x: .value("День", p.date, unit: .day), y: .value("Уровень", p.value))
                        .foregroundStyle(by: .value("Показатель", p.series))
                        .interpolationMethod(.catmullRom)
                    PointMark(x: .value("День", p.date, unit: .day), y: .value("Уровень", p.value))
                        .foregroundStyle(by: .value("Показатель", p.series))
                        .symbolSize(24)
                }
                .chartYScale(domain: 1...5)
                .chartForegroundStyleScale(["Энергия": Color.orange, "Настроение": Color.purple])
                .frame(height: 180)
            }
        }
        .card()
    }
}
