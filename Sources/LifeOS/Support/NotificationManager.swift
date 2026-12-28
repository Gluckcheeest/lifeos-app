import Foundation
import UserNotifications

/// Local notifications for task deadlines (ТЗ §5 "Автоматизации" —
/// напоминания о дедлайнах) and the daily "Сегодня" review nudge.
/// No push/server component: everything is scheduled on-device with
/// `UNUserNotificationCenter`, so it needs no backend and works offline.
@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()

    private init() {}

    /// Ask for permission once; safe to call repeatedly (no-op if already decided).
    func requestAuthorizationIfNeeded() {
        if ShotMode.active { return }
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            self.center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }

    /// Schedules (or cancels) a reminder for a task's deadline.
    /// Fires at 9:00 on the task's date. Pass `date: nil` to cancel.
    func scheduleTaskReminder(taskID: UUID, title: String, date: Date?) {
        let identifier = "task-\(taskID.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: taskIdentifiers(taskID))

        guard let date else { return }

        var components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        components.hour = 9
        components.minute = 0

        guard let fireDate = Calendar.current.date(from: components), fireDate > .now else { return }

        let content = UNMutableNotificationContent()
        content.title = "Дедлайн сегодня"
        content.body = title
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
            repeats: false
        )
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request)
    }

    /// Планирует напоминание по настройкам задачи (время, «за N минут»).
    private func taskIdentifiers(_ id: UUID) -> [String] {
        ["task-\(id.uuidString)"] + (1...5).map { "task-\(id.uuidString)-r\($0)" }
    }

    func scheduleTask(_ task: TaskItem) {
        let identifier = "task-\(task.id.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: taskIdentifiers(task.id))
        guard let date = task.date, task.status.group != .complete, task.reminderMinutes != -2 else { return }
        let cal = Calendar.current
        var fire: Date
        if task.reminderMinutes < 0 {
            if task.hasTime {
                fire = date
            } else {
                fire = cal.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
            }
        } else {
            let base = task.hasTime ? date : (cal.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date)
            fire = base.addingTimeInterval(-Double(task.reminderMinutes) * 60)
        }
        guard fire > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = task.priority == 3 ? "Важная задача" : "Напоминание"
        content.body = task.title
        content.sound = AppPrefs.reminderSoundOn ? .default : nil
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))

        if task.persistentReminder {
            for i in 1...5 {
                let again = fire.addingTimeInterval(Double(i) * 5 * 60)
                let c = UNMutableNotificationContent()
                c.title = "Напоминаю ещё раз"
                c.body = task.title
                c.sound = AppPrefs.reminderSoundOn ? .default : nil
                let t = UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: again), repeats: false)
                center.add(UNNotificationRequest(identifier: "\(identifier)-r\(i)", content: c, trigger: t))
            }
        }
    }

    /// Daily morning nudge to open "Сегодня" (ТЗ §6). Repeats every day at the given time.
    func scheduleDailyReview(hour: Int = 8, minute: Int = 30) {
        let identifier = "daily-review"
        let content = UNMutableNotificationContent()
        content.title = "Доброе утро"
        content.body = "Посмотри, что запланировано на сегодня"
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request)
    }

    func scheduleHabitReminder(hour: Int, minute: Int, sound: Bool) {
        let content = UNMutableNotificationContent()
        content.title = "Привычки"
        content.body = "Отметь, что сегодня получилось"
        content.sound = sound ? .default : nil
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: "habit-daily", content: content, trigger: trigger))
    }

    func cancelHabitReminder() {
        center.removePendingNotificationRequests(withIdentifiers: ["habit-daily"])
    }

    func cancelDailyReview() {
        center.removePendingNotificationRequests(withIdentifiers: ["daily-review"])
    }

    // MARK: Рефлексия недели и клиенты

    /// Каждое воскресенье напоминает заполнить рефлексию недели.
    func scheduleWeeklyReflection(hour: Int = 19, minute: Int = 0) {
        let content = UNMutableNotificationContent()
        content.title = "Рефлексия недели"
        content.body = "Заполни плюсы, минусы и план на следующую неделю"
        content.sound = .default
        var components = DateComponents()
        components.weekday = 1 // воскресенье
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: "weekly-reflection", content: content, trigger: trigger))
    }

    func cancelWeeklyReflection() {
        center.removePendingNotificationRequests(withIdentifiers: ["weekly-reflection"])
    }

    /// Напоминание «следующий контакт» в 10:00 в день контакта.
    func scheduleClientContact(id: UUID, name: String, date: Date?) {
        let identifier = "client-\(id.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard let date else { return }
        var components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        components.hour = 10
        components.minute = 0
        guard let fire = Calendar.current.date(from: components), fire > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = "Следующий контакт"
        content.body = name
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    func rescheduleClientContacts(_ clients: [Client]) {
        for client in clients { scheduleClientContact(id: client.id, name: client.name, date: client.nextContactDate) }
    }
}

extension NotificationManager {
    /// Напоминание о списке покупок. Передай `date: nil`, чтобы отменить.
    func scheduleShoppingReminder(listID: UUID, title: String, date: Date?) {
        let identifier = "shopping-\(listID.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        guard let date, date > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = "Список покупок"
        content.body = title
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

extension NotificationManager {
    /// Напоминание о записи питомца (в 9:00 дня события, если время не указано). `date: nil` отменяет.
    func schedulePetReminder(recordID: UUID, petName: String, title: String, date: Date?, importance: Int = 0, leadMinutes: Int = 0) {
        cancelPetReminder(recordID: recordID)
        guard let date else { return }
        let cal = Calendar.current
        var parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        if parts.hour == 0 && parts.minute == 0 { parts.hour = 9; parts.minute = 0 }
        guard let fire = cal.date(from: parts) else { return }
        let base = "pet-\(recordID.uuidString)"
        func add(_ suffix: String, _ when: Date, _ body: String) {
            guard when > Date.now else { return }
            let content = UNMutableNotificationContent()
            content.title = petName
            content.body = body
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: when)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: base + suffix, content: content, trigger: trigger))
        }
        func later(_ days: Int) -> Date { cal.date(byAdding: .day, value: days, to: fire) ?? fire }
        add("", fire, title)
        if leadMinutes > 0 { add("-lead", fire.addingTimeInterval(-Double(leadMinutes) * 60), "Скоро: " + title) }
        if importance == 1 {
            add("-r1", fire.addingTimeInterval(3600), "Не забыли? " + title)
            add("-r2", later(1), "Напоминаем: " + title)
        } else if importance >= 2 {
            add("-r1", fire.addingTimeInterval(1800), "Не забыли? " + title)
            add("-r2", fire.addingTimeInterval(7200), "Это важно: " + title)
            add("-r3", later(1), "Всё ещё не отмечено: " + title)
            add("-r4", later(2), "Всё ещё не отмечено: " + title)
            add("-r5", later(3), "Всё ещё не отмечено: " + title)
        }
    }

    /// Снимает все уведомления записи: основное, «заранее», повторы важности и приёмы курса.
    func cancelPetReminder(recordID: UUID) {
        let base = "pet-\(recordID.uuidString)"
        var ids = [base, base + "-lead"]
        for i in 1...5 { ids.append(base + "-r\(i)") }
        for i in 0..<6 { ids.append(base + "-t\(i)") }
        for i in 0..<24 { ids.append(base + "-d\(i)") }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Приёмы лекарств: каждый день по времени (без конца) или отдельные уведомления на ближайшие дни.
    func schedulePetCourse(recordID: UUID, petName: String, drug: String, dose: String, times: [String], start: Date, end: Date?, interval: Int) {
        cancelPetReminder(recordID: recordID)
        let cal = Calendar.current
        let base = "pet-\(recordID.uuidString)"
        let body = dose.isEmpty ? drug : drug + ", " + dose
        let clock: [(Int, Int)] = times.prefix(6).compactMap { t in
            let p = t.split(separator: ":").compactMap { Int($0) }
            return p.count == 2 ? (p[0], p[1]) : nil
        }
        func request(_ id: String, _ comps: DateComponents, _ repeats: Bool) {
            let content = UNMutableNotificationContent()
            content.title = petName
            content.body = body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: repeats)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
        if interval == 1 && end == nil && start <= Date.now {
            for (k, c) in clock.enumerated() {
                var comps = DateComponents()
                comps.hour = c.0
                comps.minute = c.1
                request(base + "-t\(k)", comps, true)
            }
            return
        }
        var counter = 0
        var day = max(cal.startOfDay(for: start), cal.startOfDay(for: Date.now))
        let first = cal.startOfDay(for: start)
        while counter < 24 {
            if let end, day > end { break }
            let gap = cal.dateComponents([.day], from: first, to: day).day ?? 0
            if interval <= 1 || gap % interval == 0 {
                for c in clock where counter < 24 {
                    var comps = cal.dateComponents([.year, .month, .day], from: day)
                    comps.hour = c.0
                    comps.minute = c.1
                    if let when = cal.date(from: comps), when > Date.now {
                        request(base + "-d\(counter)", comps, false)
                        counter += 1
                    }
                }
            }
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
            if cal.dateComponents([.day], from: first, to: day).day ?? 0 > 400 { break }
        }
    }
}

extension NotificationManager {
    /// Повторяющееся напоминание рутины: каждый день или раз в неделю в то же время.
    func schedulePetRoutine(recordID: UUID, petName: String, title: String, time source: Date, repeatDays: Int, leadMinutes: Int = 0) {
        let identifier = "pet-\(recordID.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        let cal = Calendar.current
        let time = source.addingTimeInterval(-Double(max(leadMinutes, 0)) * 60)
        var parts: DateComponents
        switch repeatDays {
        case 1: parts = cal.dateComponents([.hour, .minute], from: time)
        case 7: parts = cal.dateComponents([.weekday, .hour, .minute], from: time)
        default:
            parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: time)
            if time <= .now { return }
        }
        let content = UNMutableNotificationContent()
        content.title = petName
        content.body = leadMinutes > 0 ? "Через \(leadMinutes) мин: " + title : title
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeatDays > 0)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

extension NotificationManager {
    /// Напоминание о дне рождения: накануне в 20:00, каждый год.
    func scheduleBirthday(_ b: Birthday) {
        let id = "bday-\(b.id.uuidString)"
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard b.remind else { return }
        let cal = Calendar.current
        var comps = DateComponents(year: 2024, month: b.month, day: b.day) // високосный год: 29 февраля допустимо
        guard let base = cal.date(from: comps), let eve = cal.date(byAdding: .day, value: -1, to: base) else { return }
        comps = cal.dateComponents([.month, .day], from: eve)
        comps.hour = 20
        comps.minute = 0
        let content = UNMutableNotificationContent()
        content.title = "День рождения"
        content.body = "Завтра день рождения: \(b.name)"
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)))
    }

    func cancelBirthday(_ b: Birthday) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["bday-\(b.id.uuidString)"])
    }

    /// «Пора повторить»: однократное напоминание, когда пройдёт N дней с последнего раза.
    func scheduleLastTime(_ item: LastTimeItem) {
        let id = "last-\(item.id.uuidString)"
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard item.remindEveryDays > 0,
              let due = Calendar.current.date(byAdding: .day, value: item.remindEveryDays, to: item.lastDate) else { return }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: due)
        comps.hour = 10
        comps.minute = 0
        guard let fire = Calendar.current.date(from: comps), fire > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = "Пора повторить: прошло \(item.remindEveryDays) \(PetStore.plural(item.remindEveryDays, "день", "дня", "дней"))"
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
    }

    func cancelLastTime(_ item: LastTimeItem) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["last-\(item.id.uuidString)"])
    }

    /// Ежедневное напоминание выпить воды (раз в N часов в окне 9:00–21:00).
    func scheduleWaterReminders(everyHours: Int) {
        let center = UNUserNotificationCenter.current()
        let ids = (9...21).map { "water-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard everyHours > 0 else { return }
        for h in stride(from: 9, through: 21, by: everyHours) {
            let content = UNMutableNotificationContent()
            content.title = "Пора выпить воды"
            content.body = "Стакан воды — и дальше за дела"
            content.sound = .default
            let comps = DateComponents(hour: h, minute: 0)
            center.add(UNNotificationRequest(identifier: "water-\(h)", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)))
        }
    }
}

extension NotificationManager {
    /// Сигнал об окончании фокус-сессии, пока приложение свёрнуто.
    func scheduleFocusEnd(in seconds: Double, taskTitle: String?) {
        let id = "focus-end"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
        guard seconds > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Фокус завершён"
        content.body = taskTitle ?? "Можно сделать перерыв"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func cancelFocusEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["focus-end"])
    }
}
