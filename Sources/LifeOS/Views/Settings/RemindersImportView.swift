import SwiftUI
import SwiftData

/// Дела из «Напоминаний» iPhone: список только для чтения, любое можно перенести в задачи.
struct RemindersImportView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("appleReminders") private var enabled = false
    @AppStorage("importedReminders") private var importedRaw = ""
    @StateObject private var reminders = AppleReminders()
    @State private var denied = false

    private var imported: Set<String> { Set(importedRaw.split(separator: ",").map(String.init)) }

    var body: some View {
        SetScreen(title: "Напоминания iPhone") {
            SetGroup(footer: "Приложение только читает ваши напоминания. Дело можно перенести в задачи кнопкой, в «Напоминаниях» оно останется как было.") {
                SetRow(icon: "checklist", color: DS.yellow, title: "Показывать напоминания",
                       subtitle: denied ? "Нет доступа" : (enabled ? "Подключено" : "Попросим доступ при включении")) {
                    Toggle("", isOn: Binding(get: { enabled }, set: { set($0) })).labelsHidden().tint(DS.accent)
                }
            }
            if denied {
                SetGroup(footer: "Разрешите доступ в Настройках iPhone → Aurova → Напоминания.") {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    } label: {
                        SetRow(icon: "gearshape.fill", color: DS.gray, title: "Открыть настройки iPhone") {
                            Image(systemName: "arrow.up.right").foregroundStyle(DS.inkSoft)
                        }
                    }
                    .buttonStyle(PressStyle())
                }
            }
            if enabled {
                if reminders.loaded && reminders.items.isEmpty {
                    EmptyHint(systemImage: "checkmark.circle", text: "Невыполненных напоминаний нет.").card()
                }
                ForEach(grouped, id: \.0) { list, items in
                    SetGroup(title: list) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                            if i > 0 { SetDivider() }
                            row(item)
                        }
                    }
                }
            }
        }
        .task(id: enabled) { if enabled { await reminders.load() } }
    }

    private var grouped: [(String, [AppleReminders.Item])] {
        Dictionary(grouping: reminders.items, by: \.list).sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    private func row(_ item: AppleReminders.Item) -> some View {
        let done = imported.contains(item.id)
        return HStack(spacing: DS.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink).lineLimit(2)
                if let due = item.due {
                    Text(due.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated).hour().minute()))
                        .font(.caption).foregroundStyle(DS.inkSoft)
                }
            }
            Spacer(minLength: 8)
            Button { add(item) } label: {
                Text(done ? "В задачах" : "В задачи").font(.caption.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Capsule().fill(done ? DS.green.opacity(0.18) : DS.lime))
                    .foregroundStyle(done ? DS.green : DS.onLime)
            }
            .buttonStyle(PressStyle())
            .disabled(done)
        }
        .padding(.horizontal, DS.s16).padding(.vertical, 11)
    }

    private func add(_ item: AppleReminders.Item) {
        let t = TaskItem(title: item.title)
        t.notes = item.notes
        if let due = item.due { t.date = due; t.hasTime = Calendar.current.component(.hour, from: due) != 0 }
        modelContext.insert(t)
        importedRaw = (imported.union([item.id])).joined(separator: ",")
        FlightCenter.shared.fire("Добавлено в задачи", icon: "checkmark")
    }

    private func set(_ on: Bool) {
        guard on else { withAnimation(DS.Motion.tap) { enabled = false }; return }
        Task {
            let ok = await reminders.requestAccess()
            denied = !ok
            withAnimation(DS.Motion.tap) { enabled = ok }
        }
    }
}
