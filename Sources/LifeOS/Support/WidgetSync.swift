import Foundation
import SwiftData
import WidgetKit

/// Собирает снимок для виджетов и просит систему обновить их.
@MainActor
enum WidgetSync {
    static func refresh(_ context: ModelContext) {
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let days = (try? context.fetch(FetchDescriptor<HabitDay>())) ?? []
        let assistants = (try? context.fetch(FetchDescriptor<PersonalAssistant>())) ?? []

        let today = tasks.filter { $0.isToday && $0.parentTask == nil }
        let open = today.filter { $0.status.group != .complete }
        let snapshot = WidgetSnapshot(
            todayTitles: open.prefix(5).map(\.title),
            todayCount: open.count,
            doneToday: today.count - open.count,
            overdueCount: tasks.filter { $0.deadlineBadge == .overdue }.count,
            habitProgress: days.first(where: \.isToday)?.progress ?? 0,
            quote: assistants.first?.quote ?? "",
            updatedAt: .now
        )
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
