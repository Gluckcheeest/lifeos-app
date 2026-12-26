import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Настройки: профиль, оформление, уведомления, данные.
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var assistants: [PersonalAssistant]
    @AppStorage("dailyReviewEnabled") private var dailyReviewEnabled = false
    @AppStorage("weeklyReflectionEnabled") private var weeklyReflectionEnabled = false
    @AppStorage("crmEnabled") private var crmEnabled = false
    @AppStorage("appearance") private var appearance = "dark"
    @State private var confirmSeed = false
    @State private var exportURL: URL?
    @State private var importing = false
    @State private var importMessage: String?

    private var assistant: PersonalAssistant { assistants.first ?? PersonalAssistant() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack(spacing: DS.s16) {
                    Text(String((assistants.first?.name ?? "L").prefix(1)).uppercased())
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .frame(width: 64, height: 64).background(.white.opacity(0.22), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LIFE OS").font(.system(size: 11, weight: .semibold)).tracking(0.8).opacity(0.85)
                        Text(assistants.first?.name.isEmpty == false ? assistants.first!.name : "Профиль").font(.system(.title2, weight: .bold))
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(DS.s16)
                .glowTile(.habits, tl: 32, tr: 32, br: 32, bl: 14)
                .appear(0)

                card("Профиль") {
                    TextField("Имя", text: nameBinding).font(.system(.title3, weight: .semibold))
                    Divider().overlay(DS.line)
                    TextField("Цитата на главном экране", text: quoteBinding, axis: .vertical).lineLimit(1...4)
                        .font(.system(.body, weight: .semibold).italic())
                }

                card("Оформление") {
                    HStack(spacing: 6) {
                        ForEach(AppearanceChoice.allCases) { c in
                            Button { withAnimation(DS.Motion.tap) { appearance = c.rawValue } } label: {
                                Text(c.title).font(.system(.footnote, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .foregroundStyle(appearance == c.rawValue ? DS.bg : DS.ink)
                                    .background(appearance == c.rawValue ? DS.ink : DS.surfaceHigh, in: Capsule())
                            }.buttonStyle(PressStyle())
                        }
                    }
                    .sensoryFeedback(.selection, trigger: appearance)
                }

                card("Персонализация") {
                    NavigationLink { PersonalizationView() } label: {
                        HStack {
                            Label("Темы, шрифт, формат дня, город", systemImage: "slider.horizontal.3")
                                .foregroundStyle(DS.ink)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                    }
                    .buttonStyle(.plain)
                }

                card("Нижняя панель") {
                    NavigationLink { TabBarSettingsView().warmScreen() } label: {
                        HStack {
                            Label("Вкладки и порядок", systemImage: "rectangle.3.group")
                                .foregroundStyle(DS.ink)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                    }
                    .buttonStyle(.plain)
                }

                card("Уведомления") {
                    Toggle(isOn: Binding(
                        get: { dailyReviewEnabled },
                        set: { v in
                            dailyReviewEnabled = v
                            if v { NotificationManager.shared.scheduleDailyReview() } else { NotificationManager.shared.cancelDailyReview() }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Утренний обзор дня")
                            Text("Напомнит о задачах и привычках утром").font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }.tint(DS.accent)
                    Divider().overlay(DS.line)
                    Toggle(isOn: Binding(
                        get: { weeklyReflectionEnabled },
                        set: { v in
                            weeklyReflectionEnabled = v
                            if v { NotificationManager.shared.scheduleWeeklyReflection() } else { NotificationManager.shared.cancelWeeklyReflection() }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Рефлексия недели")
                            Text("По воскресеньям в 19:00").font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }.tint(DS.accent)
                    Divider().overlay(DS.line)
                    Label("Дата «следующий контакт» у клиента напомнит в 10:00", systemImage: "person.crop.circle.badge.clock")
                        .font(.footnote).foregroundStyle(DS.inkSoft)
                    Divider().overlay(DS.line)
                    Label("Напоминания о задачах с датой включены", systemImage: "bell.badge")
                        .font(.footnote).foregroundStyle(DS.inkSoft)
                }

                card("Модули") {
                    Toggle(isOn: $crmEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Показывать CRM")
                            Text("Клиенты и оплаты, скрыт по умолчанию").font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }.tint(DS.accent)
                }

                card("Синхронизация") {
                    Label("iCloud (личная база)", systemImage: "icloud").foregroundStyle(DS.ink)
                    Text("Данные синхронизируются между устройствами через iCloud на реальном устройстве. В симуляторе всё хранится локально.")
                        .font(.footnote).foregroundStyle(DS.inkSoft)
                }

                card("Резервная копия") {
                    if let url = exportURL {
                        ShareLink(item: url) { Label("Поделиться файлом копии", systemImage: "square.and.arrow.up").foregroundStyle(DS.accent) }
                    }
                    Button { exportURL = DataExporter.export(modelContext) } label: {
                        Label(exportURL == nil ? "Создать копию данных (JSON)" : "Обновить копию", systemImage: "externaldrive").foregroundStyle(DS.ink)
                    }
                    Button { importing = true } label: {
                        Label("Восстановить из файла копии", systemImage: "arrow.down.doc").foregroundStyle(DS.ink)
                    }
                    if let importMessage { Text(importMessage).font(.footnote).foregroundStyle(DS.green) }
                    Text("В копию входят задачи со связями, подзадачами и блокировками, цели, идеи, привычки, сферы, заметки, рефлексии, wishlist, клиенты и оплаты, поездки, курсы, контент, библиотека и обложки. Пароли из «Доступов» в копию не попадают.")
                        .font(.footnote).foregroundStyle(DS.inkSoft)
                }

                card("Данные") {
                    Button { confirmSeed = true } label: {
                        Label(DemoSeeder.isSeeded ? "Демо-данные уже загружены" : "Загрузить демо-данные", systemImage: "sparkles").foregroundStyle(DS.accent)
                    }
                    .disabled(DemoSeeder.isSeeded)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Добавить демо-данные к текущим?", isPresented: $confirmSeed, titleVisibility: .visible) {
            Button("Добавить") { DemoSeeder.seed(modelContext) }
            Button("Отмена", role: .cancel) {}
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            if let r = DataImporter.importBackup(from: url, into: modelContext) {
                importMessage = "Добавлено: \(r.added), уже было: \(r.skipped)"
                WidgetSync.refresh(modelContext)
            } else {
                importMessage = "Не удалось прочитать файл копии"
            }
        }
        .onAppear(perform: ensureAssistantExists)
    }

    private func card<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(title.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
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
