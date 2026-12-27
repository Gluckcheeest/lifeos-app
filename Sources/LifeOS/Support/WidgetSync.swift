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

        let startOfToday = Calendar.current.startOfDay(for: .now)
        let contents = (try? context.fetch(FetchDescriptor<ContentItem>())) ?? []
        let nextPost = contents
            .filter { $0.status != "Опубликовано" && ($0.publishDate ?? .distantPast) >= startOfToday }
            .sorted { ($0.publishDate ?? .distantFuture) < ($1.publishDate ?? .distantFuture) }
            .first
        let shopping = ((try? context.fetch(FetchDescriptor<ShoppingList>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []).first
        let petInfo = petSummary(context)
        let today = tasks.filter { $0.isToday && $0.parentTask == nil }
        let open = today.filter { $0.status.group != .complete }
        let base = WidgetSnapshot(
            todayTitles: open.prefix(5).map(\.title),
            todayCount: open.count,
            doneToday: today.count - open.count,
            overdueCount: tasks.filter { $0.deadlineBadge == .overdue }.count,
            habitProgress: days.first(where: \.isToday)?.progress ?? 0,
            quote: assistants.first?.quote ?? "",
            updatedAt: .now,
            reflectionFilled: reflectionFilled(context),
            nextPostTopic: nextPost?.topic,
            nextPostPlatform: nextPost?.platform,
            nextPostDate: nextPost?.publishDate,
            shoppingListName: shopping?.name,
            shoppingOpen: shopping?.openCount ?? 0,
            shoppingTitles: shopping?.allItems.filter { !$0.isChecked }.sorted { $0.addedAt < $1.addedAt }.prefix(6).map { $0.emoji + " " + $0.name } ?? [],
            petName: petInfo.name,
            petOverdue: petInfo.overdue,
            petLines: petInfo.lines
        )
        var snapshot = base
        let water = (try? context.fetch(FetchDescriptor<WaterEntry>())) ?? []
        snapshot.waterMl = Int(water.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.effective }.rounded())
        let goal = UserDefaults.standard.integer(forKey: "waterGoal")
        snapshot.waterGoal = goal > 0 ? goal : 2000
        let weights = ((try? context.fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? [])
        snapshot.weightKg = weights.first?.kg
        if let first = weights.first, let weekAgo = Calendar.current.date(byAdding: .day, value: -30, to: .now),
           let old = weights.last(where: { $0.date >= weekAgo }), old.id != first.id {
            snapshot.weightDelta = first.kg - old.kg
        }
        let wg = UserDefaults.standard.double(forKey: "weightGoal")
        snapshot.weightGoal = wg > 0 ? wg : nil
        snapshot.save()
        NotificationManager.shared.rescheduleClientContacts((try? context.fetch(FetchDescriptor<Client>())) ?? [])
        WidgetCenter.shared.reloadAllTimelines()
        WatchBridge.shared.push(context)
    }

    private static func petSummary(_ context: ModelContext) -> (name: String?, overdue: Int, lines: [String]) {
        let pets = (try? context.fetch(FetchDescriptor<Pet>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        guard let first = pets.first else { return (nil, 0, []) }
        let all = (try? context.fetch(FetchDescriptor<PetRecord>())) ?? []
        let items = PetToday.items(pets: pets, records: all)
        let overdue = items.filter { $0.overdue }.count
        let many = pets.count > 1
        let lines = items.prefix(4).map { i -> String in
            let when = i.overdue ? i.time.formatted(.dateTime.day().month(.abbreviated).locale(DS.ru)) : PetClock.hm(i.time)
            return (many ? i.pet.name + ": " : "") + i.title + " · " + when
        }
        return (many ? "Питомцы" : first.name, overdue, Array(lines))
    }

    private static func reflectionFilled(_ context: ModelContext) -> Int? {
        let monday = WeeklyReflection.monday(of: .now)
        let all = (try? context.fetch(FetchDescriptor<WeeklyReflection>())) ?? []
        return all.first(where: { $0.weekStart == monday })?.filledCount
    }
}
