import SwiftUI
import SwiftData

/// "Настройки" (ТЗ §6) — profile (name/quote shown on the Dashboard greeting)
/// plus placeholders for the Phase 3 modules not yet built.
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var assistants: [PersonalAssistant]
    @AppStorage("dailyReviewEnabled") private var dailyReviewEnabled = false
    @AppStorage("crmEnabled") private var crmEnabled = false

    private var assistant: PersonalAssistant {
        assistants.first ?? PersonalAssistant()
    }

    var body: some View {
        Group {
            Form {
                Section("Профиль") {
                    TextField("Имя", text: nameBinding)
                    TextField("Цитата на дашборде", text: quoteBinding, axis: .vertical)
                }

                Section("Синхронизация") {
                    Label("CloudKit (личная база)", systemImage: "icloud")
                    Text("Синхронизация между устройствами через приватную базу CloudKit. Для работы на реальном устройстве нужен Apple Developer аккаунт и настроенный контейнер (ТЗ §7).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Уведомления") {
                    Toggle("Напоминание о дедлайнах", isOn: .constant(true))
                        .disabled(true)
                    Text("Включается автоматически для задач с датой.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Toggle("Утренний обзор дня", isOn: Binding(
                        get: { dailyReviewEnabled },
                        set: { newValue in
                            dailyReviewEnabled = newValue
                            if newValue {
                                NotificationManager.shared.scheduleDailyReview()
                            } else {
                                NotificationManager.shared.cancelDailyReview()
                            }
                        }
                    ))
                }

                Section("Данные") {
                    Button("Загрузить демо-данные") {
                        DemoSeeder.seed(modelContext)
                    }
                }
                Section("Модули") {
                    Toggle("Показывать CRM", isOn: $crmEnabled)
                    Text("CRM — опциональный модуль для клиентской работы (ТЗ §4.4). Скрыт по умолчанию.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Настройки")
            .onAppear(perform: ensureAssistantExists)
        }
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { assistant.name },
            set: { newValue in
                assistant.name = newValue
                try? modelContext.save()
            }
        )
    }

    private var quoteBinding: Binding<String> {
        Binding(
            get: { assistant.quote },
            set: { newValue in
                assistant.quote = newValue
                try? modelContext.save()
            }
        )
    }

    private func ensureAssistantExists() {
        guard assistants.isEmpty else { return }
        modelContext.insert(PersonalAssistant())
        try? modelContext.save()
    }
}

#Preview {
    SettingsView()
        .modelContainer(PreviewData.container)
}
