import SwiftUI
import EventKit

/// Подключение Календаря iPhone: события показываются в месячном календаре.
struct CalendarSyncView: View {
    @AppStorage("appleCalendar") private var enabled = false
    @StateObject private var apple = AppleCalendar()
    @State private var status = EKEventStore.authorizationStatus(for: .event)

    var body: some View {
        SetScreen(title: "Календарь iPhone") {
            SetGroup(footer: "События только читаются, ничего не меняется и не копируется. Они появляются в месячном календаре под задачами, у дня с событием добавляется фиолетовая точка.") {
                SetRow(icon: "calendar.badge.clock", color: DS.purple, title: "Показывать события", subtitle: stateText) {
                    Toggle("", isOn: Binding(get: { enabled }, set: { set($0) })).labelsHidden().tint(DS.accent)
                }
            }
            if status == .denied || status == .restricted {
                SetGroup(footer: "Доступ к календарю запрещён. Разрешите его в Настройках iPhone → Aurova → Календари.") {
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
        }
    }

    private var stateText: String {
        switch status {
        case .fullAccess: return enabled ? "Подключено" : "Доступ есть, показ выключен"
        case .denied, .restricted: return "Нет доступа"
        default: return "Попросим доступ при включении"
        }
    }

    private func set(_ on: Bool) {
        guard on else { withAnimation(DS.Motion.tap) { enabled = false }; return }
        Task {
            let ok = await apple.requestAccess()
            status = EKEventStore.authorizationStatus(for: .event)
            withAnimation(DS.Motion.tap) { enabled = ok }
        }
    }
}
