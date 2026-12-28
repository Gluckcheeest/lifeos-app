import Foundation
import SwiftData
import WatchConnectivity

/// Связь с Apple Watch: шлёт список дел на сегодня и принимает отметки с часов.
final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()

    func start() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        s.delegate = self
        s.activate()
    }

    // MARK: Отправка

    @MainActor
    func push(_ context: ModelContext) {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return }
        let payload = Self.buildPayload(context)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? s.updateApplicationContext([WatchPayload.contextKey: data])
    }

    @MainActor
    static func buildPayload(_ context: ModelContext) -> WatchPayload {
        var items: [WatchItem] = []
        let days = (try? context.fetch(FetchDescriptor<HabitDay>())) ?? []
        if let day = days.first(where: \.isToday) {
            for (i, h) in HabitDay.items.enumerated() {
                items.append(WatchItem(id: "habit:\(i)", group: "Привычки", title: h.title, detail: "", icon: h.icon, done: day[keyPath: h.keyPath]))
            }
        }
        let pets = (try? context.fetch(FetchDescriptor<Pet>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        let records = (try? context.fetch(FetchDescriptor<PetRecord>())) ?? []
        for i in PetToday.items(pets: pets, records: records) {
            let when = i.overdue ? "просрочено" : PetClock.hm(i.time)
            let icon = i.intake != nil ? "pills" : (i.record.category == "Еда" ? "fork.knife" : (i.record.category == "Прогулка" ? "figure.walk" : "bell"))
            items.append(WatchItem(id: "pet:" + i.id, group: "Питомцы", title: i.title, detail: i.pet.name + " · " + when, icon: icon, done: false))
        }
        return WatchPayload(items: items, updatedAt: .now)
    }

    // MARK: Приём отметок

    @MainActor
    private func apply(_ id: String) {
        let context = AppModelContainer.shared.mainContext
        if id.hasPrefix("habit:"), let idx = Int(id.dropFirst(6)), idx >= 0, idx < HabitDay.items.count {
            let days = (try? context.fetch(FetchDescriptor<HabitDay>())) ?? []
            let day: HabitDay
            if let d = days.first(where: \.isToday) { day = d } else {
                day = HabitDay(date: .now)
                context.insert(day)
            }
            day[keyPath: HabitDay.items[idx].keyPath].toggle()
            try? context.save()
        } else if id.hasPrefix("pet:") {
            let key = String(id.dropFirst(4))
            let pets = (try? context.fetch(FetchDescriptor<Pet>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
            let records = (try? context.fetch(FetchDescriptor<PetRecord>())) ?? []
            if let item = PetToday.items(pets: pets, records: records).first(where: { $0.id == key }) {
                PetToday.complete(item, records: records, context: context)
            }
        }
        WidgetSync.refresh(context)
        push(context)
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in self.push(AppModelContainer.shared.mainContext) }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.push(AppModelContainer.shared.mainContext) }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        if let id = message[WatchPayload.toggleKey] as? String {
            Task { @MainActor in self.apply(id) }
        }
        replyHandler(["ok": true])
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let id = userInfo[WatchPayload.toggleKey] as? String {
            Task { @MainActor in self.apply(id) }
        }
    }
}
