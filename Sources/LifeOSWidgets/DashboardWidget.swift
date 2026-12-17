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

// MARK: - Рефлексия недели

struct ReflectionWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DashboardEntry

    private var filled: Int { entry.snapshot.reflectionFilled ?? 0 }
    private var progress: Double { min(Double(filled) / 11, 1) }

    var body: some View {
        if family == .accessoryCircular {
            Gauge(value: progress) { Text("") } currentValueLabel: { Text("\(filled)") }
                .gaugeStyle(.accessoryCircularCapacity)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("РЕФЛЕКСИЯ НЕДЕЛИ").font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(W.soft)
                HStack(spacing: 10) {
                    Ring(value: progress).frame(width: 40, height: 40)
                    Text("\(filled)/11").font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(W.ink)
                }
                Spacer(minLength: 0)
                Text(entry.snapshot.reflectionFilled == nil ? "Неделя ещё не начата" : (filled >= 11 ? "Всё заполнено" : "Заполни до воскресенья"))
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(W.soft)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

struct ReflectionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ReflectionWidget", provider: DashboardProvider()) { entry in
            ReflectionWidgetView(entry: entry).containerBackground(for: .widget) { W.background }
        }
        .configurationDisplayName("Рефлексия недели")
        .description("Сколько полей рефлексии заполнено на этой неделе.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

// MARK: - Ближайшая публикация

struct NextPostWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DashboardEntry

    var body: some View {
        if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) {
                Text("Публикация").font(.headline)
                Text(entry.snapshot.nextPostTopic ?? "Ничего не запланировано").font(.caption).lineLimit(2)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("БЛИЖАЙШАЯ ПУБЛИКАЦИЯ").font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(W.soft)
                if let topic = entry.snapshot.nextPostTopic {
                    Text(topic.isEmpty ? "Без темы" : topic).font(.system(size: 17, weight: .semibold)).foregroundStyle(W.ink).lineLimit(3)
                    Spacer(minLength: 0)
                    if let platform = entry.snapshot.nextPostPlatform, !platform.isEmpty {
                        Text(platform).font(.system(size: 12, weight: .medium)).foregroundStyle(W.soft)
                    }
                    if let date = entry.snapshot.nextPostDate {
                        Text(date.formatted(.dateTime.locale(Locale(identifier: "ru_RU")).day().month(.wide)))
                            .font(.system(size: 12)).foregroundStyle(W.soft)
                    }
                } else {
                    Text("Ничего не запланировано").font(.system(size: 14)).foregroundStyle(W.soft)
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

struct NextPostWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextPostWidget", provider: DashboardProvider()) { entry in
            NextPostWidgetView(entry: entry).containerBackground(for: .widget) { W.background }
        }
        .configurationDisplayName("Ближайшая публикация")
        .description("Тема, платформа и дата следующей публикации из контент-плана.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

// MARK: - Список покупок

struct ShoppingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DashboardEntry

    var body: some View {
        let s = entry.snapshot
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "cart").font(.system(size: 11))
                    Text("\(s.shoppingOpen)").font(.system(size: 18, weight: .bold, design: .rounded))
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Купить: \(s.shoppingOpen)").font(.headline)
                Text(s.shoppingTitles.prefix(2).joined(separator: ", ")).font(.caption).lineLimit(2)
            }
        case .systemMedium:
            HStack(alignment: .top, spacing: 16) {
                count(s)
                list(s, limit: 5)
            }
        default:
            VStack(alignment: .leading, spacing: 4) {
                count(s)
                Spacer(minLength: 0)
                Text(s.shoppingTitles.first ?? "Список пуст").font(.system(size: 12)).foregroundStyle(W.soft).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func count(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text((s.shoppingListName ?? "ПОКУПКИ").uppercased()).font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(W.soft).lineLimit(1)
            Text("\(s.shoppingOpen)").font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(W.ink)
            Text("осталось купить").font(.system(size: 12)).foregroundStyle(W.soft)
        }
    }

    private func list(_ s: WidgetSnapshot, limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(s.shoppingTitles.prefix(limit).enumerated()), id: \.offset) { _, t in
                HStack(spacing: 8) {
                    Circle().stroke(W.soft, lineWidth: 1.5).frame(width: 12, height: 12)
                    Text(t).font(.system(size: 13, weight: .medium)).foregroundStyle(W.ink).lineLimit(1)
                }
            }
            if s.shoppingTitles.isEmpty { Text("Список пуст").font(.system(size: 13)).foregroundStyle(W.soft) }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ShoppingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShoppingWidget", provider: DashboardProvider()) { entry in
            ShoppingWidgetView(entry: entry).containerBackground(for: .widget) { W.background }
        }
        .configurationDisplayName("Список покупок")
        .description("Что осталось купить в первом списке.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}


// MARK: - Питомец

struct PetWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DashboardEntry

    var body: some View {
        let s = entry.snapshot
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(s.petName ?? "Питомец").font(.headline)
                Text(s.petLines.first ?? "Дел нет").font(.caption).lineLimit(2)
            }
        case .systemMedium:
            HStack(alignment: .top, spacing: 16) {
                head(s)
                lines(s, limit: 4)
            }
        default:
            VStack(alignment: .leading, spacing: 4) {
                head(s)
                Spacer(minLength: 0)
                Text(s.petLines.first ?? "Дел нет").font(.system(size: 12)).foregroundStyle(W.soft).lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func head(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("🐾 " + (s.petName ?? "Питомцы").uppercased()).font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(W.soft).lineLimit(1)
            Text("\(s.petOverdue)").font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(s.petOverdue > 0 ? W.red : W.ink)
            Text(s.petOverdue > 0 ? "просрочено" : "всё вовремя").font(.system(size: 12)).foregroundStyle(W.soft)
        }
    }

    private func lines(_ s: WidgetSnapshot, limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(s.petLines.prefix(limit).enumerated()), id: \.offset) { _, t in
                Text(t).font(.system(size: 13, weight: .medium)).foregroundStyle(W.ink).lineLimit(1)
            }
            if s.petLines.isEmpty { Text("Дел нет").font(.system(size: 13)).foregroundStyle(W.soft) }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PetWidget", provider: DashboardProvider()) { entry in
            PetWidgetView(entry: entry).containerBackground(for: .widget) { W.background }
        }
        .configurationDisplayName("Питомец")
        .description("Ближайшие прививки, обработки и визиты.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
