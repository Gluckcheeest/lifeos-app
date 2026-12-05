import SwiftUI
import SwiftData

/// "Личный ассистент" / главный экран (ТЗ §3.4, §6). Reproduces the Notion
/// formula-driven greeting card: greeting, date, overdue tasks list, and a
/// one-tap bulk reschedule action ("Перенести просроченные").
struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var assistants: [PersonalAssistant]
    @Query(sort: \TaskItem.date) private var allTasks: [TaskItem]

    private var assistant: PersonalAssistant {
        assistants.first ?? PersonalAssistant()
    }

    private var todayTasks: [TaskItem] {
        allTasks.filter { $0.isToday && $0.status.group != .complete }
    }

    private var overdueTasks: [TaskItem] {
        allTasks.filter { $0.deadlineBadge == .overdue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    greetingCard
                    if !overdueTasks.isEmpty {
                        overdueCard
                    }
                    todayCard
                }
                .padding()
            }
            .navigationTitle("Сегодня")
            .onAppear(perform: ensureAssistantExists)
        }
    }

    private var greetingCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(greetingText)
                .font(.title2.bold())
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .foregroundStyle(.secondary)
            if !assistant.quote.isEmpty {
                Text(assistant.quote)
                    .font(.subheadline.italic())
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var greetingText: String {
        assistant.name.isEmpty ? "Привет!" : "Привет, \(assistant.name)"
    }

    private var overdueCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Просроченные задачи: \(overdueTasks.count)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Spacer()
                Button("Перенести на сегодня", action: rescheduleOverdueTasks)
                    .font(.footnote.weight(.semibold))
            }
            ForEach(overdueTasks) { task in
                Text("• \(task.title)")
                    .font(.footnote)
            }
        }
        .padding()
        .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Задачи на сегодня")
                .font(.headline)
            if todayTasks.isEmpty {
                Text("На сегодня ничего не запланировано.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(todayTasks) { task in
                    HStack {
                        Text(task.title)
                        Spacer()
                        Text(task.status.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    /// "Кнопка просроченных задач" — ТЗ §5.3: bulk-sets every overdue task's
    /// date to today in one tap.
    private func rescheduleOverdueTasks() {
        for task in overdueTasks {
            task.date = .now
        }
        try? modelContext.save()
    }

    private func ensureAssistantExists() {
        guard assistants.isEmpty else { return }
        modelContext.insert(PersonalAssistant())
        try? modelContext.save()
    }
}

#Preview {
    DashboardView()
        .modelContainer(PreviewData.container)
}
