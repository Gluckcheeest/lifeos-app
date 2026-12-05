import SwiftUI
import SwiftData

/// "Привычки" (ТЗ §3.5, §6) — today's checklist, auto-created on first open.
struct HabitsTodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allHabits: [HabitDay]

    private var today: HabitDay {
        allHabits.first(where: \.isToday) ?? HabitDay(date: .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ProgressView(value: today.progress) {
                        Text("Прогресс дня")
                    }
                    .padding(.vertical, 4)
                }

                Section("Чек-лист") {
                    checklistToggle("Спорт", keyPath: \.sport)
                    checklistToggle("Вода с лимоном", keyPath: \.waterWithLemon)
                    checklistToggle("Дневник", keyPath: \.journal)
                    checklistToggle("Английский", keyPath: \.english)
                    checklistToggle("Учёт финансов", keyPath: \.financeTracking)
                    checklistToggle("Медитация", keyPath: \.meditation)
                    checklistToggle("Чтение", keyPath: \.reading)
                }

                Section("Энергия") {
                    Picker("Уровень энергии", selection: energyBinding) {
                        Text("Не указан").tag(Int?.none)
                        ForEach(1...5, id: \.self) { level in
                            Text("\(level)").tag(Int?.some(level))
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle(Date.now.formatted(date: .abbreviated, time: .omitted))
            .onAppear(perform: ensureTodayExists)
        }
    }

    private func checklistToggle(_ title: String, keyPath: ReferenceWritableKeyPath<HabitDay, Bool>) -> some View {
        Toggle(title, isOn: Binding(
            get: { today[keyPath: keyPath] },
            set: { newValue in
                today[keyPath: keyPath] = newValue
                try? modelContext.save()
            }
        ))
    }

    private var energyBinding: Binding<Int?> {
        Binding(
            get: { today.energyLevel },
            set: { newValue in
                today.energyLevel = newValue
                try? modelContext.save()
            }
        )
    }

    private func ensureTodayExists() {
        guard !allHabits.contains(where: \.isToday) else { return }
        modelContext.insert(HabitDay(date: .now))
        try? modelContext.save()
    }
}

#Preview {
    HabitsTodayView()
        .modelContainer(PreviewData.container)
}
