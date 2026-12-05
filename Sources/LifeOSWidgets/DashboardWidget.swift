import WidgetKit
import SwiftUI

/// Home Screen widget for the Dashboard (ТЗ §6.1). This first iteration
/// renders placeholder content; wiring it to the real SwiftData store
/// requires sharing an App Group container between the app and the
/// extension target — tracked as a follow-up, not part of this scaffold.
struct DashboardEntry: TimelineEntry {
    let date: Date
    let todayTaskCount: Int
    let overdueTaskCount: Int
}

struct DashboardProvider: TimelineProvider {
    func placeholder(in context: Context) -> DashboardEntry {
        DashboardEntry(date: .now, todayTaskCount: 3, overdueTaskCount: 1)
    }

    func getSnapshot(in context: Context, completion: @escaping (DashboardEntry) -> Void) {
        completion(DashboardEntry(date: .now, todayTaskCount: 3, overdueTaskCount: 1))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DashboardEntry>) -> Void) {
        let entry = DashboardEntry(date: .now, todayTaskCount: 3, overdueTaskCount: 1)
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct DashboardWidgetView: View {
    var entry: DashboardEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Life OS")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(entry.todayTaskCount) задач на сегодня")
                .font(.headline)
            if entry.overdueTaskCount > 0 {
                Text("\(entry.overdueTaskCount) просрочено")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
    }
}

struct DashboardWidget: Widget {
    let kind = "DashboardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DashboardProvider()) { entry in
            DashboardWidgetView(entry: entry)
        }
        .configurationDisplayName("Life OS — Сегодня")
        .description("Задачи на сегодня и просроченные.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    DashboardWidget()
} timeline: {
    DashboardEntry(date: .now, todayTaskCount: 3, overdueTaskCount: 1)
}
