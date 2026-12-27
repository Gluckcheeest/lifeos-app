import SwiftUI
import SwiftData
import Charts

/// «Вес»: быстрая запись, динамика за период и цель.
struct WeightView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WeightEntry.date, order: .reverse) private var entries: [WeightEntry]
    @AppStorage("weightGoal") private var goal = 0.0
    @AppStorage("weightRange") private var range = 30
    @State private var input = ""
    @State private var showGoal = false
    @State private var goalText = ""
    @FocusState private var focused: Bool

    private var latest: WeightEntry? { entries.first }
    private var visible: [WeightEntry] {
        guard let from = Calendar.current.date(byAdding: .day, value: -range, to: .now) else { return entries }
        return entries.filter { $0.date >= from }.sorted { $0.date < $1.date }
    }
    private var change: Double? {
        guard let first = visible.first, let last = visible.last, visible.count > 1 else { return nil }
        return last.kg - first.kg
    }

    private func fmt(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Вес", subtitle: goal > 0 ? "Цель \(fmt(goal)) кг" : "Без цели") {
                    CircleIconButton(systemImage: "target") { goalText = goal > 0 ? fmt(goal) : ""; showGoal = true }
                }
                AuroraHero(gamma: .habits, caption: "Сейчас",
                           value: latest.map { "\(fmt($0.kg)) кг" } ?? "–",
                           subtitle: heroSubtitle, progress: nil, icon: "scalemass.fill")
                    .appear(0)

                HStack(spacing: DS.s8) {
                    TextField("Вес, кг", text: $input)
                        .keyboardType(.decimalPad).focused($focused)
                        .font(DS.number(22))
                        .padding(.horizontal, DS.s16).padding(.vertical, 12)
                        .background(GlassSurface(radius: DS.rM))
                    PillButton(title: "Записать", systemImage: "plus", prominent: true) { save() }
                        .disabled(parsed == nil)
                }
                .appear(1)

                HStack {
                    AuroraSegmented(selection: $range, items: [(30, "30 дн"), (90, "90 дн"), (365, "Год")])
                }

                if visible.count >= 2 {
                    chart.card().appear(2)
                } else {
                    EmptyHint(systemImage: "chart.line.uptrend.xyaxis", text: "График появится после двух записей.").card()
                }

                if !entries.isEmpty {
                    SectionHeader("Записи")
                    VStack(spacing: 0) {
                        ForEach(Array(entries.prefix(30).enumerated()), id: \.element.id) { i, e in
                            if i > 0 { Divider().overlay(DS.line) }
                            HStack {
                                Text(e.date.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated).year()))
                                    .font(.subheadline).foregroundStyle(DS.inkSoft)
                                Spacer()
                                Text("\(fmt(e.kg)) кг").font(DS.number(17)).foregroundStyle(DS.ink)
                                Button { withAnimation(DS.Motion.tap) { modelContext.delete(e) } } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(DS.inkSoft.opacity(0.6))
                                }
                                .buttonStyle(.plain).padding(.leading, DS.s8)
                            }
                            .padding(.vertical, 10)
                        }
                    }
                    .padding(.horizontal, DS.s16)
                    .background(GlassSurface())
                    .clipShape(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .scrollDismissesKeyboard(.interactively)
        .alert("Цель по весу", isPresented: $showGoal) {
            TextField("кг", text: $goalText).keyboardType(.decimalPad)
            Button("Сохранить") { goal = Double(goalText.replacingOccurrences(of: ",", with: ".")) ?? 0 }
            Button("Без цели", role: .destructive) { goal = 0 }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var heroSubtitle: String {
        var parts: [String] = []
        if let c = change {
            parts.append((c > 0 ? "+" : "") + fmt(c) + " кг за период")
        }
        if goal > 0, let l = latest {
            let d = l.kg - goal
            parts.append(abs(d) < 0.05 ? "цель достигнута" : (d > 0 ? "до цели \(fmt(d)) кг" : "ниже цели на \(fmt(-d)) кг"))
        }
        return parts.isEmpty ? "запиши первое взвешивание" : parts.joined(separator: " · ")
    }

    private var parsed: Double? {
        guard let v = Double(input.replacingOccurrences(of: ",", with: ".")), v > 20, v < 400 else { return nil }
        return v
    }

    private func save() {
        guard let v = parsed else { return }
        let e = WeightEntry()
        e.kg = v; e.date = Date()
        modelContext.insert(e)
        input = ""; focused = false
        FlightCenter.shared.fire("Записано \(fmt(v)) кг", icon: "scalemass.fill")
    }

    private var chart: some View {
        let lo = (visible.map(\.kg).min() ?? 0) - 1
        let hi = (visible.map(\.kg).max() ?? 0) + 1
        return Chart {
            ForEach(visible) { e in
                LineMark(x: .value("Дата", e.date), y: .value("кг", e.kg))
                    .interpolationMethod(.monotone).foregroundStyle(DS.lime)
                PointMark(x: .value("Дата", e.date), y: .value("кг", e.kg)).foregroundStyle(DS.lime)
            }
            if goal > 0 {
                RuleMark(y: .value("Цель", goal)).foregroundStyle(DS.inkSoft.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .chartYScale(domain: min(lo, goal > 0 ? goal - 1 : lo)...max(hi, goal > 0 ? goal + 1 : hi))
        .frame(height: 200)
    }
}
