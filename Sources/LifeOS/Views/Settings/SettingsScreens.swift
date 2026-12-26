import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - Тема и вид

struct AppearanceSettingsView: View {
    @AppStorage("appearance") private var appearance = "dark"

    private func symbol(_ c: AppearanceChoice) -> String {
        switch c {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    var body: some View {
        SetScreen(title: "Тема и вид") {
            VStack(alignment: .leading, spacing: 6) {
                Text("ТЕМА").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft).padding(.leading, 6)
                HStack(spacing: DS.s12) {
                    ForEach(AppearanceChoice.allCases) { c in
                        let selected = appearance == c.rawValue
                        Button {
                            withAnimation(DS.Motion.tap) { appearance = c.rawValue }
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: symbol(c)).font(.system(size: 22, weight: .medium))
                                Text(c.title).font(.system(.footnote, weight: .semibold))
                            }
                            .foregroundStyle(DS.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                            .background(GlassSurface(radius: DS.rM))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.rM, style: .continuous)
                                    .strokeBorder(selected ? DS.lime : Color.clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .sensoryFeedback(.selection, trigger: appearance)
            }
            SetGroup(footer: "Шрифт, формат дня, город для погоды и темы главного экрана.") {
                SetLink(icon: "textformat", color: DS.purple, title: "Шрифт и формат дня") { PersonalizationView() }
                SetDivider()
                SetLink(icon: "rectangle.3.group", color: DS.blue, title: "Нижняя панель", subtitle: "Какие вкладки показывать и в каком порядке") { TabBarSettingsView() }
            }
        }
    }
}

// MARK: - Уведомления дня

struct NotificationsSettingsView: View {
    @AppStorage("dailyReviewEnabled") private var dailyReviewEnabled = false
    @AppStorage("weeklyReflectionEnabled") private var weeklyReflectionEnabled = false

    var body: some View {
        SetScreen(title: "Уведомления") {
            SetGroup(footer: "Остальные напоминания (о задачах, привычках, питомцах, днях рождения) настраиваются в своих разделах.") {
                SetToggle(icon: "sun.max", color: DS.yellow, title: "Утренний обзор дня", subtitle: "Напомнит о задачах и привычках утром",
                          isOn: Binding(get: { dailyReviewEnabled }, set: { v in
                    dailyReviewEnabled = v
                    if v { NotificationManager.shared.scheduleDailyReview() } else { NotificationManager.shared.cancelDailyReview() }
                }))
                SetDivider()
                SetToggle(icon: "calendar.badge.clock", color: DS.purple, title: "Рефлексия недели", subtitle: "По воскресеньям в 19:00",
                          isOn: Binding(get: { weeklyReflectionEnabled }, set: { v in
                    weeklyReflectionEnabled = v
                    if v { NotificationManager.shared.scheduleWeeklyReflection() } else { NotificationManager.shared.cancelWeeklyReflection() }
                }))
            }
            SetGroup {
                SetRow(icon: "person.crop.circle.badge.clock", color: DS.blue, title: "Следующий контакт у клиента", subtitle: "Напомнит в 10:00 в назначенный день") { EmptyView() }
                SetDivider()
                SetRow(icon: "bell.badge", color: DS.red, title: "Задачи с датой", subtitle: "Напоминания включены, детали на экране «Задачи и напоминания»") { EmptyView() }
            }
        }
    }
}

// MARK: - Задачи и напоминания

struct TaskRemindersSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPrefs.defaultReminderKey) private var defaultReminder = -1
    @AppStorage(AppPrefs.badgeKey) private var badge = "off"
    @AppStorage(AppPrefs.soundKey) private var sound = true
    @AppStorage("carryOver") private var carryOver = false

    private var reminderOn: Binding<Bool> {
        Binding(get: { defaultReminder != -2 }, set: { defaultReminder = $0 ? -1 : -2 })
    }

    var body: some View {
        SetScreen(title: "Задачи и напоминания") {
            SetGroup(title: "Напоминание по умолчанию",
                     footer: "Когда у новой задачи есть срок, напоминание добавится само. Его можно изменить или убрать в самой задаче.") {
                SetToggle(icon: "bell.badge", color: DS.purple, title: "Добавлять напоминание", isOn: reminderOn)
                if defaultReminder != -2 {
                    SetDivider()
                    SetRow(icon: "timer", color: DS.blue, title: "За сколько") {
                        Picker("", selection: $defaultReminder) {
                            ForEach(ReminderChoice.options.filter { $0.minutes != -2 }, id: \.minutes) { Text($0.title).tag($0.minutes) }
                        }
                        .labelsHidden().tint(DS.inkSoft)
                    }
                }
                SetDivider()
                SetToggle(icon: "speaker.wave.2", color: DS.pink, title: "Звук напоминаний", subtitle: "Применится к задачам, сохранённым после изменения", isOn: $sound)
            }

            SetGroup(title: "Цифра на иконке", footer: "Число появляется на иконке приложения на домашнем экране.") {
                ForEach(Array(BadgeMode.allCases.enumerated()), id: \.element.id) { index, mode in
                    if index > 0 { SetDivider() }
                    Button {
                        withAnimation(DS.Motion.tap) { badge = mode.rawValue }
                        BadgeManager.refresh(modelContext)
                    } label: {
                        SetRow(icon: mode.symbol, color: mode == .off ? DS.gray : (mode == .today ? DS.blue : DS.red), title: mode.title, subtitle: mode.subtitle) {
                            Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(DS.accent)
                                .opacity(badge == mode.rawValue ? 1 : 0)
                        }
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .sensoryFeedback(.selection, trigger: badge)

            SetGroup(footer: "Невыполненные задачи прошлых дней сами переедут на сегодня, ничего не потеряется.") {
                SetToggle(icon: "arrow.uturn.forward", color: DS.green, title: "Переносить невыполненные", isOn: $carryOver)
            }
        }
    }
}

// MARK: - Модули и демо-данные

struct ModulesSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("crmEnabled") private var crmEnabled = false
    @State private var confirmSeed = false

    var body: some View {
        SetScreen(title: "Модули и демо") {
            SetGroup(footer: "CRM скрыт по умолчанию. Включи, если ведёшь клиентов и оплаты.") {
                SetToggle(icon: "person.2", color: DS.blue, title: "Показывать CRM", subtitle: "Клиенты, оплаты и отзывы", isOn: $crmEnabled)
            }
            SetGroup(footer: "Демо-данные добавляются к текущим, ничего не заменяется.") {
                Button { confirmSeed = true } label: {
                    SetRow(icon: "sparkles", color: DS.accent, title: DemoSeeder.isSeeded ? "Демо-данные уже загружены" : "Загрузить демо-данные") { EmptyView() }
                }
                .buttonStyle(PressStyle())
                .disabled(DemoSeeder.isSeeded)
            }
        }
        .confirmationDialog("Добавить демо-данные к текущим?", isPresented: $confirmSeed, titleVisibility: .visible) {
            Button("Добавить") { DemoSeeder.seed(modelContext) }
            Button("Отмена", role: .cancel) {}
        }
    }
}

// MARK: - Резервные копии

struct BackupView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @State private var exportURL: URL?
    @State private var importing = false
    @State private var message: String?
    @State private var autos: [AutoBackup.Entry] = []
    @State private var restoreTarget: AutoBackup.Entry?

    private var lastText: String {
        lastBackup == 0 ? "Копия ещё не создавалась" : "Последняя: " + Date(timeIntervalSince1970: lastBackup).formatted(date: .abbreviated, time: .shortened)
    }

    var body: some View {
        SetScreen(title: "Резервная копия") {
            SetGroup(title: "Копия в файл", footer: "Один JSON-файл со всеми данными и фото. Его можно сохранить в «Файлы», отправить себе или перенести на другое устройство.") {
                Button {
                    exportURL = DataExporter.export(modelContext)
                    lastBackup = Date.now.timeIntervalSince1970
                } label: {
                    SetRow(icon: "square.and.arrow.up", color: DS.blue, title: exportURL == nil ? "Создать копию" : "Обновить копию", subtitle: lastText) { EmptyView() }
                }
                .buttonStyle(PressStyle())
                if let url = exportURL {
                    SetDivider()
                    ShareLink(item: url) {
                        SetRow(icon: "paperplane", color: DS.green, title: "Поделиться файлом копии") { EmptyView() }
                    }
                    .buttonStyle(PressStyle())
                }
                SetDivider()
                Button { importing = true } label: {
                    SetRow(icon: "square.and.arrow.down", color: DS.purple, title: "Восстановить из файла", subtitle: "Добавит то, чего сейчас нет, дубли не создаются") { EmptyView() }
                }
                .buttonStyle(PressStyle())
            }

            SetGroup(title: "Копии на устройстве", footer: "Каждый день приложение само сохраняет копию и хранит три последних. Если задачи пропали, верни их отсюда.") {
                if autos.isEmpty {
                    SetRow(icon: "clock.arrow.circlepath", color: DS.gray, title: "Первая копия появится сегодня") { EmptyView() }
                } else {
                    ForEach(Array(autos.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { SetDivider() }
                        Button { restoreTarget = entry } label: {
                            SetRow(icon: "clock.arrow.circlepath", color: DS.accent, title: entry.date.formatted(date: .abbreviated, time: .shortened), subtitle: StorageInfo.text(entry.size)) {
                                Text("Вернуть").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.accent)
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }

            if let message {
                Text(message).font(.footnote.weight(.medium)).foregroundStyle(DS.green).padding(.horizontal, 6)
            }

            VStack(alignment: .leading, spacing: DS.s12) {
                Label("Сохраняется", systemImage: "checkmark.circle.fill").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.green)
                Text("Задачи с подзадачами и связями, шаблоны, цели, идеи, привычки, сферы жизни, заметки, рефлексии, покупки и рецепты, питомцы, дни рождения, «Последний раз», вода, wishlist, клиенты и оплаты, поездки, курсы, контент, библиотека, обложки и фото.")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
                Divider().overlay(DS.line)
                Label("Не сохраняется", systemImage: "xmark.circle.fill").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.red)
                Text("Пароли из «Доступов», вложения к задачам, корзина и настройки приложения (тема, вкладки, напоминания).")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            }
            .card()
        }
        .onAppear { autos = AutoBackup.list() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            restore(from: url)
        }
        .confirmationDialog("Вернуть данные из этой копии?", isPresented: Binding(get: { restoreTarget != nil }, set: { if !$0 { restoreTarget = nil } }), titleVisibility: .visible) {
            Button("Вернуть") { if let e = restoreTarget { restore(from: e.url) }; restoreTarget = nil }
            Button("Отмена", role: .cancel) { restoreTarget = nil }
        } message: {
            Text("Добавится то, чего сейчас нет. Существующее останется как есть.")
        }
    }

    private func restore(from url: URL) {
        if let r = DataImporter.importBackup(from: url, into: modelContext) {
            message = "Добавлено: \(r.added), уже было: \(r.skipped)"
            WidgetSync.refresh(modelContext)
        } else {
            message = "Не удалось прочитать файл копии"
        }
    }
}

// MARK: - Хранилище

struct StorageView: View {
    @Query private var attachments: [TaskAttachment]
    @State private var appData = 0
    @State private var cache = 0
    @State private var backups = 0
    @State private var cleared = false

    private var attachmentBytes: Int { attachments.reduce(0) { $0 + ($1.data?.count ?? 0) } }
    private var otherData: Int { max(0, appData - backups) }
    private var total: Int { max(1, otherData + backups + cache) }

    private func segment(_ value: Int, _ width: CGFloat) -> CGFloat {
        max(value > 0 ? 6 : 0, width * CGFloat(value) / CGFloat(total))
    }

    var body: some View {
        SetScreen(title: "Хранилище") {
            VStack(alignment: .leading, spacing: DS.s12) {
                Text(StorageInfo.text(otherData + backups + cache))
                    .font(DS.number(34)).foregroundStyle(DS.ink)
                Text("занимает приложение на устройстве").font(.footnote).foregroundStyle(DS.inkSoft)
                GeometryReader { geo in
                    HStack(spacing: 3) {
                        Capsule().fill(DS.blue).frame(width: segment(otherData, geo.size.width))
                        Capsule().fill(DS.accent).frame(width: segment(backups, geo.size.width))
                        Capsule().fill(DS.yellow).frame(width: segment(cache, geo.size.width))
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: 10)
                .animation(DS.Motion.move, value: total)
            }
            .card()

            SetGroup {
                SetRow(icon: "internaldrive", color: DS.blue, title: "Данные приложения", subtitle: "Задачи, заметки, фото, обложки") {
                    Text(StorageInfo.text(otherData)).foregroundStyle(DS.inkSoft)
                }
                SetDivider()
                SetRow(icon: "paperclip", color: DS.purple, title: "Вложения к задачам", subtitle: "Входят в данные приложения") {
                    Text(StorageInfo.text(attachmentBytes)).foregroundStyle(DS.inkSoft)
                }
                SetDivider()
                SetRow(icon: "clock.arrow.circlepath", color: DS.accent, title: "Копии на устройстве", subtitle: "Три последних дня") {
                    Text(StorageInfo.text(backups)).foregroundStyle(DS.inkSoft)
                }
            }

            SetGroup(title: "Кэш", footer: "Временные файлы вроде карт и превью. Чистить можно смело, нужное загрузится снова.") {
                SetRow(icon: "wind", color: DS.yellow, title: "Кэш загрузок") {
                    Text(StorageInfo.text(cache)).foregroundStyle(DS.inkSoft)
                }
                SetDivider()
                Button {
                    StorageInfo.clearCache()
                    withAnimation(DS.Motion.move) { cache = StorageInfo.size(of: StorageInfo.cacheURL); cleared = true }
                } label: {
                    SetRow(icon: "trash", color: DS.red, title: cleared ? "Кэш очищен" : "Очистить кэш") { EmptyView() }
                }
                .buttonStyle(PressStyle())
                .sensoryFeedback(.success, trigger: cleared)
            }
        }
        .onAppear {
            appData = StorageInfo.appData
            backups = StorageInfo.size(of: AutoBackup.directory)
            cache = StorageInfo.size(of: StorageInfo.cacheURL)
        }
    }
}
