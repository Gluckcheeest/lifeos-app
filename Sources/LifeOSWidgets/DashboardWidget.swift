import WidgetKit
import SwiftUI

private enum W {
    static let ink = Color.white
    static let soft = Color.white.opacity(0.78)
    static let accent = Color.white
    static let red = Color(red: 1.0, green: 0.88, blue: 0.82)
    static let background = LinearGradient(
        colors: [Color(red: 0.36, green: 0.28, blue: 0.58), Color(red: 0.90, green: 0.45, blue: 0.36)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct DashboardEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct DashboardProvider: TimelineProvider {
    private static let sample = WidgetSnapshot(
        todayTitles: ["Записать урок для курса", "Оплатить аренду", "Созвон с поставщиком"],
        todayCount: 3, doneToday: 1, overdueCount: 1, habitProgress: 0.57, quote: "", updatedAt: .now
    )

    func placeholder(in context: Context) -> DashboardEntry { DashboardEntry(date: .now, snapshot: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (DashboardEntry) -> Void) {
        completion(DashboardEntry(date: .now, snapshot: context.isPreview ? Self.sample : WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DashboardEntry>) -> Void) {
        let entry = DashboardEntry(date: .now, snapshot: WidgetSnapshot.load())
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

private struct Ring: View {
    let value: Double
    var line: CGFloat = 6
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.25), lineWidth: line)
            Circle().trim(from: 0, to: max(0.01, value))
                .stroke(W.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

struct DashboardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DashboardEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.snapshot.habitProgress) { Text("") } currentValueLabel: {
                Text("\(entry.snapshot.todayCount)")
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Сегодня: \(entry.snapshot.todayCount)").font(.headline)
                if let first = entry.snapshot.todayTitles.first { Text(first).font(.caption).lineLimit(2) }
                if entry.snapshot.overdueCount > 0 { Text("Просрочено: \(entry.snapshot.overdueCount)").font(.caption2) }
            }
        case .systemMedium:
            HStack(alignment: .top, spacing: 16) {
                small
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(entry.snapshot.todayTitles.prefix(4).enumerated()), id: \.offset) { _, title in
                        HStack(spacing: 8) {
                            Circle().stroke(W.soft, lineWidth: 1.5).frame(width: 12, height: 12)
                            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(W.ink).lineLimit(1)
                        }
                    }
                    if entry.snapshot.todayTitles.isEmpty {
                        Text("Свободный день").font(.system(size: 13)).foregroundStyle(W.soft)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        default:
            small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("СЕГОДНЯ").font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(W.soft)
                Spacer()
            }
            HStack(alignment: .center, spacing: 10) {
                Text("\(entry.snapshot.todayCount)")
                    .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(W.ink)
                    .contentTransition(.numericText())
                Ring(value: entry.snapshot.habitProgress).frame(width: 30, height: 30)
            }
            Text("задач").font(.system(size: 12)).foregroundStyle(W.soft)
            Spacer(minLength: 0)
            if entry.snapshot.overdueCount > 0 {
                Text("Просрочено: \(entry.snapshot.overdueCount)").font(.system(size: 11, weight: .semibold)).foregroundStyle(W.red)
            } else {
                Text("Выполнено: \(entry.snapshot.doneToday)").font(.system(size: 11, weight: .medium)).foregroundStyle(W.soft)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct DashboardWidget: Widget {
    let kind = "DashboardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DashboardProvider()) { entry in
            DashboardWidgetView(entry: entry)
                .containerBackground(for: .widget) { W.background }
        }
        .configurationDisplayName("Life OS — Сегодня")
        .description("Задачи на сегодня, просроченные и прогресс привычек.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}
