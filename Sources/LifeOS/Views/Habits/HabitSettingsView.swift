import SwiftUI

/// Настройки привычек: сортировка, показ на главной, ежедневное напоминание.
struct HabitSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("habitSortDone") private var sortDoneLast = true
    @AppStorage("habitShowToday") private var showToday = true
    @AppStorage("habitReminderOn") private var reminderOn = false
    @AppStorage("habitReminderMinutes") private var reminderMinutes = 20 * 60
    @AppStorage("habitReminderSound") private var sound = true

    private var timeBinding: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now) ?? .now },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                reminderMinutes = (c.hour ?? 20) * 60 + (c.minute ?? 0)
                apply()
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Список") {
                    Toggle("Выполненные — в конец", isOn: $sortDoneLast)
                    Toggle("Показывать на главном экране", isOn: $showToday)
                }
                Section {
                    Toggle("Ежедневное напоминание", isOn: $reminderOn)
                        .onChange(of: reminderOn) { _, _ in apply() }
                    if reminderOn {
                        DatePicker("Время", selection: timeBinding, displayedComponents: [.hourAndMinute])
                        Toggle("Со звуком", isOn: $sound)
                            .onChange(of: sound) { _, _ in apply() }
                    }
                } header: {
                    Text("Напоминание")
                } footer: {
                    Text("Придёт уведомление «Отметь привычки» в выбранное время.")
                }
            }
            .navigationTitle("Настройки привычек")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
    }

    private func apply() {
        if reminderOn {
            NotificationManager.shared.requestAuthorizationIfNeeded()
            NotificationManager.shared.scheduleHabitReminder(hour: reminderMinutes / 60, minute: reminderMinutes % 60, sound: sound)
        } else {
            NotificationManager.shared.cancelHabitReminder()
        }
    }
}
