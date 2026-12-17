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
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            self.center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }

    /// Schedules (or cancels) a reminder for a task's deadline.
    /// Fires at 9:00 on the task's date. Pass `date: nil` to cancel.
    func scheduleTaskReminder(taskID: UUID, title: String, date: Date?) {
        let identifier = "task-\(taskID.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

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
    func schedulePetReminder(recordID: UUID, petName: String, title: String, date: Date?) {
        let identifier = "pet-\(recordID.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        guard let date else { return }
        var parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        if parts.hour == 0 && parts.minute == 0 { parts.hour = 9; parts.minute = 0 }
        guard let fire = Calendar.current.date(from: parts), fire > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = petName
        content.body = title
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    func cancelPetReminder(recordID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["pet-\(recordID.uuidString)"])
    }
}

extension NotificationManager {
    /// Повторяющееся напоминание рутины: каждый день или раз в неделю в то же время.
    func schedulePetRoutine(recordID: UUID, petName: String, title: String, time: Date, repeatDays: Int) {
        let identifier = "pet-\(recordID.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        let cal = Calendar.current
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
        content.body = title
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeatDays > 0)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}
