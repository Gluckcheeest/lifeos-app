import Foundation
import SwiftData
import UserNotifications

/// Общие настройки задач и напоминаний.
enum AppPrefs {
    static let defaultReminderKey = "defaultReminder"
    static let badgeKey = "badgeMode"
    static let soundKey = "reminderSound"
    static let weekStartKey = "weekStart"

    /// Первый день недели в календарях: 2 — понедельник, 1 — воскресенье.
    static var firstWeekday: Int {
        let v = UserDefaults.standard.object(forKey: weekStartKey) as? Int ?? 2
        return v == 1 ? 1 : 2
    }

    /// Подписи дней недели в порядке, начиная с выбранного первого дня.
    static var weekdayLabels: [String] {
        let all = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]
        let shift = firstWeekday - 1
        return Array(all[shift...] + all[..<shift])
    }

    /// Напоминание для новых задач (минуты до срока; -1 = в срок, -2 = без напоминания).
    static var defaultReminder: Int {
        UserDefaults.standard.object(forKey: defaultReminderKey) as? Int ?? -1
    }

    static var reminderSoundOn: Bool {
        UserDefaults.standard.object(forKey: soundKey) as? Bool ?? true
    }
}

/// Что показывать цифрой на иконке приложения.
enum BadgeMode: String, CaseIterable, Identifiable {
    case off, today, missed
    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Без цифры"
        case .today: return "Дела на сегодня"
        case .missed: return "Пропущенные"
        }
    }

    var subtitle: String {
        switch self {
        case .off: return "Иконка остаётся чистой"
        case .today: return "Сколько незавершённых дел на сегодня"
        case .missed: return "Задачи, срок которых уже прошёл"
        }
    }

    var symbol: String {
        switch self {
        case .off: return "bell.slash"
        case .today: return "checklist"
        case .missed: return "exclamationmark.bubble"
        }
    }
}

@MainActor
enum BadgeManager {
    static var mode: BadgeMode {
        BadgeMode(rawValue: UserDefaults.standard.string(forKey: AppPrefs.badgeKey) ?? "off") ?? .off
    }

    static func count(in context: ModelContext, mode: BadgeMode) -> Int {
        guard mode != .off, let tasks = try? context.fetch(FetchDescriptor<TaskItem>()) else { return 0 }
        let cal = Calendar.current
        let start = cal.startOfDay(for: .now)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? start
        let open = tasks.filter { $0.parentTask == nil && $0.status.group != .complete && !$0.wontDo }
        switch mode {
        case .off:
            return 0
        case .today:
            return open.filter { t in
                guard let d = t.date else { return false }
                return d >= start && d < end
            }.count
        case .missed:
            return open.filter { t in
                guard let d = t.date else { return false }
                return t.hasTime ? d < Date.now : d < start
            }.count
        }
    }

    static func refresh(_ context: ModelContext) {
        if ShotMode.active { return }
        let n = count(in: context, mode: mode)
        Task { try? await UNUserNotificationCenter.current().setBadgeCount(n) }
    }
}

/// Ежедневная копия данных на устройстве: хранятся три последних.
@MainActor
enum AutoBackup {
    static let keep = 3

    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    struct Entry: Identifiable {
        let url: URL
        let date: Date
        let size: Int
        var id: URL { url }
    }

    static func runIfNeeded(_ context: ModelContext) {
        if ShotMode.active { return }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let target = directory.appendingPathComponent("auto-\(f.string(from: .now)).json")
        guard !FileManager.default.fileExists(atPath: target.path),
              let temp = DataExporter.export(context) else { return }
        try? FileManager.default.copyItem(at: temp, to: target)
        try? FileManager.default.removeItem(at: temp)
        let old = list().dropFirst(keep)
        for entry in old { try? FileManager.default.removeItem(at: entry.url) }
    }

    static func list() -> [Entry] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])) ?? []
        let entries: [Entry] = urls.filter { $0.pathExtension == "json" }.map { url in
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            return Entry(url: url, date: values?.contentModificationDate ?? .distantPast, size: values?.fileSize ?? 0)
        }
        return entries.sorted { $0.date > $1.date }
    }
}

/// Размеры данных приложения для экрана «Хранилище».
enum StorageInfo {
    static func size(of url: URL) -> Int {
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else { return 0 }
        var total = 0
        for case let file as URL in walker {
            let v = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            if v?.isRegularFile == true { total += v?.fileSize ?? 0 }
        }
        return total
    }

    static var appData: Int {
        size(of: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])
    }

    static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    }

    static func clearCache() {
        let urls = (try? FileManager.default.contentsOfDirectory(at: cacheURL, includingPropertiesForKeys: nil)) ?? []
        for url in urls { try? FileManager.default.removeItem(at: url) }
    }

    static func text(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
