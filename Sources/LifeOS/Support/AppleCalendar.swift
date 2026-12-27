import Foundation
import EventKit

/// Чтение событий из Календаря iOS (только чтение).
@MainActor
final class AppleCalendar: ObservableObject {
    struct Item: Identifiable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let allDay: Bool
        let calendar: String
    }

    @Published private(set) var byDay: [String: [Item]] = [:]
    @Published private(set) var denied = false
    private let store = EKEventStore()

    func requestAccess() async -> Bool {
        let ok = (try? await store.requestFullAccessToEvents()) ?? false
        denied = !ok
        return ok
    }

    func load(month: Date) async {
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess else { byDay = [:]; return }
        let cal = Calendar.current
        guard let start = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let end = cal.date(byAdding: .month, value: 1, to: start) else { return }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        var result: [String: [Item]] = [:]
        for e in store.events(matching: predicate) {
            let item = Item(id: e.eventIdentifier ?? UUID().uuidString, title: e.title ?? "Без названия",
                            start: e.startDate, end: e.endDate, allDay: e.isAllDay, calendar: e.calendar?.title ?? "")
            // Событие на несколько дней попадает в каждый день.
            var d = cal.startOfDay(for: max(e.startDate, start))
            let last = min(e.endDate, end)
            repeat {
                result[DiaryEntry.key(for: d), default: []].append(item)
                d = cal.date(byAdding: .day, value: 1, to: d) ?? end
            } while d < last
        }
        for k in result.keys { result[k]?.sort { $0.start < $1.start } }
        byDay = result
    }

    func items(on day: Date) -> [Item] { byDay[DiaryEntry.key(for: day)] ?? [] }
}

/// Чтение невыполненных дел из «Напоминаний» iOS (только чтение).
@MainActor
final class AppleReminders: ObservableObject {
    struct Item: Identifiable {
        let id: String
        let title: String
        let due: Date?
        let list: String
        let notes: String
    }

    @Published private(set) var items: [Item] = []
    @Published private(set) var loaded = false
    private let store = EKEventStore()

    var hasAccess: Bool { EKEventStore.authorizationStatus(for: .reminder) == .fullAccess }

    func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToReminders()) ?? false
    }

    func load() async {
        guard hasAccess else { items = []; loaded = true; return }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        let result: [Item] = await withCheckedContinuation { cont in
            store.fetchReminders(matching: predicate) { reminders in
                let mapped = (reminders ?? []).map { r in
                    Item(id: r.calendarItemIdentifier, title: r.title ?? "Без названия",
                         due: r.dueDateComponents.flatMap { Calendar.current.date(from: $0) },
                         list: r.calendar?.title ?? "", notes: r.notes ?? "")
                }
                cont.resume(returning: mapped)
            }
        }
        items = result.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        loaded = true
    }

    func items(on day: Date) -> [Item] {
        items.filter { $0.due.map { Calendar.current.isDate($0, inSameDayAs: day) } == true }
    }
}
