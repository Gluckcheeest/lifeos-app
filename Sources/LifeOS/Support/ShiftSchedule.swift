import Foundation

/// График работы: обычная неделя (пн–пт) или цикл «N рабочих / M выходных» от выбранной даты.
enum ShiftSchedule {
    static let defaults = UserDefaults.standard

    static var isCycle: Bool { defaults.string(forKey: "shiftMode") == "cycle" }
    static var workDays: Int { max(1, defaults.object(forKey: "shiftWork") as? Int ?? 2) }
    static var offDays: Int { max(1, defaults.object(forKey: "shiftOff") as? Int ?? 2) }
    static var anchor: Date {
        let t = defaults.double(forKey: "shiftAnchor")
        return t > 0 ? Date(timeIntervalSince1970: t) : Calendar.current.startOfDay(for: Date())
    }

    static func isWork(_ date: Date, cal: Calendar = .current) -> Bool {
        isWork(date, cal: cal, mode: isCycle ? "cycle" : "week", work: workDays, off: offDays, anchor: anchor)
    }

    static func isWork(_ date: Date, cal: Calendar, mode: String, work: Int, off: Int, anchor: Date) -> Bool {
        guard mode == "cycle" else { return !cal.isDateInWeekend(date) }
        let a = cal.startOfDay(for: anchor), d = cal.startOfDay(for: date)
        let diff = cal.dateComponents([.day], from: a, to: d).day ?? 0
        let period = max(1, work) + max(1, off)
        let pos = ((diff % period) + period) % period
        return pos < max(1, work)
    }
}
