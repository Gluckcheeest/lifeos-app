import SwiftUI

/// Быстрый перенос задачи: готовые варианты и точный выбор даты.
struct RescheduleSheet: View {
    let task: TaskItem
    var onDone: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Date

    init(task: TaskItem, onDone: @escaping () -> Void) {
        self.task = task
        self.onDone = onDone
        _picked = State(initialValue: task.date ?? .now)
    }

    private var cal: Calendar { Calendar.current }

    private struct Option: Identifiable {
        let id: String
        let title: String
        let icon: String
        let date: Date?
    }

    private var options: [Option] {
        let today = cal.startOfDay(for: .now)
        func add(_ d: Int) -> Date { cal.date(byAdding: .day, value: d, to: today) ?? today }
        let wd = cal.component(.weekday, from: today)
        let toSaturday = (7 - wd + 7) % 7
        let toMonday = ((2 - wd) + 7) % 7
        return [
            Option(id: "today", title: "Сегодня", icon: "sun.max", date: today),
            Option(id: "tomorrow", title: "Завтра", icon: "sunrise", date: add(1)),
            Option(id: "weekend", title: "В выходные", icon: "leaf", date: add(toSaturday == 0 ? 7 : toSaturday)),
            Option(id: "monday", title: "В понедельник", icon: "calendar.badge.clock", date: add(toMonday == 0 ? 7 : toMonday)),
            Option(id: "week", title: "Через неделю", icon: "arrow.uturn.forward", date: add(7)),
            Option(id: "backlog", title: "В бэклог", icon: "tray", date: nil)
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s16) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: DS.s8) {
                        ForEach(options) { o in
                            Button { apply(o.date) } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: o.icon).foregroundStyle(DS.ink)
                                    Text(o.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, DS.s12).frame(height: 48)
                                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    VStack(spacing: DS.s8) {
                        DatePicker("Дата", selection: $picked, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .tint(DS.lime)
                        PillButton(title: "Перенести", systemImage: "checkmark", prominent: true) { apply(picked) }
                    }
                    .card()
                }
                .padding(DS.s16)
            }
            .warmScreen()
            .navigationTitle("Перенести")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private func apply(_ date: Date?) {
        withAnimation(DS.Motion.move) { task.date = date }
        onDone()
        FlightCenter.shared.fire(date == nil ? "В бэклоге" : "Перенесено", icon: "calendar")
        dismiss()
    }
}
