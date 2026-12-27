import SwiftUI
import SwiftData

/// Настройки: профиль и разделы по группам, с поиском.
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var assistants: [PersonalAssistant]
    @Query private var trashed: [TrashedTask]
    @State private var query = ""

    private var assistant: PersonalAssistant { assistants.first ?? PersonalAssistant() }

    private struct Entry: Identifiable {
        let id: String
        let group: String
        let icon: String
        let color: Color
        let title: String
        let subtitle: String
        let keywords: String
        let destination: () -> AnyView
    }

    private let groups = ["Внешний вид", "Задачи", "Уведомления", "Данные"]

    private var entries: [Entry] {
        [
            Entry(id: "theme", group: "Внешний вид", icon: "paintbrush.fill", color: DS.blue, title: "Тема и вид",
                  subtitle: "Светлая, тёмная или как в системе", keywords: "оформление тема светлая тёмная темная авто",
                  destination: { AnyView(AppearanceSettingsView()) }),
            Entry(id: "font", group: "Внешний вид", icon: "textformat", color: DS.purple, title: "Шрифт и формат дня",
                  subtitle: "Шрифт, город, темы главного экрана", keywords: "шрифт город погода формат дня главный экран персонализация",
                  destination: { AnyView(PersonalizationView()) }),
            Entry(id: "applecal", group: "Внешний вид", icon: "calendar.badge.clock", color: DS.purple, title: "Календарь iPhone",
                  subtitle: "События рядом с задачами", keywords: "календарь iphone apple события синхронизация eventkit",
                  destination: { AnyView(CalendarSyncView()) }),
            Entry(id: "reminders", group: "Внешний вид", icon: "checklist", color: DS.yellow, title: "Напоминания iPhone",
                  subtitle: "Перенос дел из приложения «Напоминания»", keywords: "напоминания iphone apple reminders импорт siri дела",
                  destination: { AnyView(RemindersImportView()) }),
            Entry(id: "weekstart", group: "Внешний вид", icon: "calendar", color: DS.red, title: "Начало недели",
                  subtitle: "С понедельника или с воскресенья", keywords: "неделя понедельник воскресенье календарь первый день",
                  destination: { AnyView(WeekStartView()) }),
            Entry(id: "shifts", group: "Внешний вид", icon: "calendar.badge.clock", color: DS.blue, title: "График работы",
                  subtitle: "Неделя или цикл «2 через 2»", keywords: "график смены рабочие выходные цикл два через два календарь",
                  destination: { AnyView(ShiftScheduleView()) }),
            Entry(id: "homeblocks", group: "Внешний вид", icon: "square.stack.3d.up.fill", color: DS.green, title: "Главный экран",
                  subtitle: "Какие блоки показывать и в каком порядке", keywords: "главный экран блоки сегодня порядок сводка скрыть",
                  destination: { AnyView(HomeBlocksView()) }),
            Entry(id: "tabbar", group: "Внешний вид", icon: "rectangle.3.group", color: DS.pink, title: "Нижняя панель",
                  subtitle: "Вкладки и их порядок", keywords: "таб бар вкладки панель порядок",
                  destination: { AnyView(TabBarSettingsView()) }),

            Entry(id: "reminders", group: "Задачи", icon: "bell.badge.fill", color: DS.red, title: "Задачи и напоминания",
                  subtitle: "Напоминание по умолчанию, цифра на иконке, перенос", keywords: "напоминание звук значок иконка цифра бейдж перенос невыполненных",
                  destination: { AnyView(TaskRemindersSettingsView()) }),
            Entry(id: "templates", group: "Задачи", icon: "doc.on.doc.fill", color: DS.purple, title: "Шаблоны задач",
                  subtitle: "Задача с чек-листом в одно касание", keywords: "шаблон шаблоны заготовка чек-лист",
                  destination: { AnyView(TaskTemplatesView()) }),
            Entry(id: "stats", group: "Задачи", icon: "chart.bar.fill", color: DS.green, title: "Статистика",
                  subtitle: "Серия, динамика, когда вы успеваете", keywords: "статистика серия рекорд динамика график выполнено",
                  destination: { AnyView(TaskStatsView()) }),
            Entry(id: "trash", group: "Задачи", icon: "trash.fill", color: DS.gray, title: "Корзина",
                  subtitle: "Удалённые задачи хранятся 14 дней", keywords: "корзина удалённые удаленные восстановить",
                  destination: { AnyView(TaskTrashView()) }),

            Entry(id: "notify", group: "Уведомления", icon: "bell.fill", color: DS.yellow, title: "Уведомления дня",
                  subtitle: "Утренний обзор и рефлексия недели", keywords: "уведомления утро обзор рефлексия неделя",
                  destination: { AnyView(NotificationsSettingsView()) }),

            Entry(id: "backup", group: "Данные", icon: "externaldrive.fill", color: DS.blue, title: "Резервная копия",
                  subtitle: "Файл, автокопии за 3 дня, восстановление", keywords: "резервная копия бэкап экспорт импорт восстановить сохранить файл",
                  destination: { AnyView(BackupView()) }),
            Entry(id: "storage", group: "Данные", icon: "internaldrive.fill", color: DS.green, title: "Хранилище",
                  subtitle: "Сколько занимает приложение, кэш", keywords: "хранилище память место кэш очистить",
                  destination: { AnyView(StorageView()) }),
            Entry(id: "modules", group: "Данные", icon: "square.grid.2x2.fill", color: DS.accent, title: "Модули и демо",
                  subtitle: "CRM, демо-данные", keywords: "модули crm клиенты демо данные",
                  destination: { AnyView(ModulesSettingsView()) }),
        ]
    }

    private var matches: [Entry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return [] }
        return entries.filter { ($0.title + " " + $0.subtitle + " " + $0.keywords).lowercased().contains(q) }
    }

    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                hero.appear(0)

                VStack(spacing: 0) {
                    TextField("Имя", text: nameBinding).font(.system(.title3, weight: .semibold))
                        .padding(.horizontal, DS.s16).padding(.vertical, 12)
                    Divider().overlay(DS.line).padding(.leading, DS.s16)
                    TextField("Цитата на главном экране", text: quoteBinding, axis: .vertical).lineLimit(1...4)
                        .font(.system(.body, weight: .semibold).italic())
                        .padding(.horizontal, DS.s16).padding(.vertical, 12)
                }
                .background(GlassSurface())
                .clipShape(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                .appear(1)

                searchField.appear(2)

                if searching {
                    if matches.isEmpty {
                        EmptyHint(systemImage: "magnifyingglass", text: "Ничего не нашлось.\nПопробуй другое слово.")
                            .frame(maxWidth: .infinity).padding(.top, 30)
                    } else {
                        SetGroup { rows(matches) }
                    }
                } else {
                    ForEach(Array(groups.enumerated()), id: \.element) { index, group in
                        SetGroup(title: group) { rows(entries.filter { $0.group == group }) }
                            .appear(3 + index)
                    }
                    SetGroup(footer: "Данные синхронизируются между устройствами через iCloud на реальном устройстве. В симуляторе всё хранится локально.") {
                        SetRow(icon: "icloud.fill", color: DS.blue, title: "Синхронизация", subtitle: "iCloud, личная база") { EmptyView() }
                    }
                    .appear(7)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 110)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: ensureAssistantExists)
    }

    private var hero: some View {
        HStack(spacing: DS.s16) {
            Text(String((assistants.first?.name ?? "A").prefix(1)).uppercased())
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .frame(width: 64, height: 64).background(.white.opacity(0.22), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("AUROVA").font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                Text(assistants.first?.name.isEmpty == false ? assistants.first!.name : "Профиль").font(.system(.title2, weight: .bold))
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .glowTile(.habits, tl: 32, tr: 32, br: 32, bl: 14)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
            TextField("Найти настройку", text: $query).submitLabel(.search)
            if searching {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(DS.inkSoft) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DS.s12).padding(.vertical, 11)
        .background(GlassSurface(radius: DS.rM))
    }

    @ViewBuilder
    private func rows(_ list: [Entry]) -> some View {
        ForEach(Array(list.enumerated()), id: \.element.id) { index, e in
            if index > 0 { SetDivider() }
            SetLink(icon: e.icon, color: e.color, title: e.title, subtitle: e.subtitle,
                    value: e.id == "trash" && !trashed.isEmpty ? "\(trashed.count)" : nil) { e.destination() }
        }
    }

    private var nameBinding: Binding<String> {
        Binding(get: { assistant.name }, set: { assistant.name = $0; try? modelContext.save() })
    }

    private var quoteBinding: Binding<String> {
        Binding(get: { assistant.quote }, set: { assistant.quote = $0; try? modelContext.save() })
    }

    private func ensureAssistantExists() {
        guard assistants.isEmpty else { return }
        modelContext.insert(PersonalAssistant())
        try? modelContext.save()
    }
}
