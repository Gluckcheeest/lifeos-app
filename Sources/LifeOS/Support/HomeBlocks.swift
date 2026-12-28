import SwiftUI

/// Блоки главного экрана: порядок и видимость хранятся одной строкой «id:1,id:0».
enum HomeBlock: String, CaseIterable, Identifiable {
    case overdue, today, habits, mood, pets, life, goals, ideas, shortcuts, memories, streaks

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overdue: return "Просроченное"
        case .today: return "Задачи на сегодня"
        case .habits: return "Привычки"
        case .mood: return "Настроение"
        case .pets: return "Питомцы"
        case .life: return "Погода, вода, шаги"
        case .goals: return "Цели в фокусе"
        case .ideas: return "Идеи в работе"
        case .shortcuts: return "Быстрые переходы"
        case .memories: return "В этот день раньше"
        case .streaks: return "Дни без этого"
        }
    }

    var subtitle: String {
        switch self {
        case .overdue: return "Только когда есть что догонять"
        case .today: return "Список дел на день"
        case .habits: return "Отметки за сегодня"
        case .mood: return "Как проходит день"
        case .pets: return "Прогулки и уход"
        case .life: return "Темы выбираются в персонализации"
        case .goals: return "Только когда есть цели в фокусе"
        case .ideas: return "Только когда есть активные идеи"
        case .shortcuts: return "Ссылки на разделы"
        case .memories: return "Только когда есть записи за этот день"
        case .streaks: return "Только когда есть счётчики"
        }
    }

    var icon: String {
        switch self {
        case .overdue: return "exclamationmark.circle"
        case .today: return "checklist"
        case .habits: return "flame"
        case .mood: return "face.smiling"
        case .pets: return "pawprint"
        case .life: return "cloud.sun"
        case .goals: return "target"
        case .ideas: return "lightbulb"
        case .shortcuts: return "square.grid.2x2"
        case .memories: return "clock.arrow.circlepath"
        case .streaks: return "flame"
        }
    }

    /// Разбор строки: неизвестное отбрасывается, недостающие блоки дописываются включёнными.
    static func layout(from raw: String) -> [(block: HomeBlock, visible: Bool)] {
        var result: [(HomeBlock, Bool)] = []
        for part in raw.split(separator: ",") {
            let pieces = part.split(separator: ":")
            guard pieces.count == 2, let block = HomeBlock(rawValue: String(pieces[0])),
                  !result.contains(where: { $0.0 == block }) else { continue }
            result.append((block, pieces[1] == "1"))
        }
        for block in allCases where !result.contains(where: { $0.0 == block }) { result.append((block, true)) }
        return result.map { (block: $0.0, visible: $0.1) }
    }

    static func raw(from layout: [(block: HomeBlock, visible: Bool)]) -> String {
        layout.map { "\($0.block.rawValue):\($0.visible ? 1 : 0)" }.joined(separator: ",")
    }
}

/// Экран «Главный экран»: порядок стрелками и включение/выключение блоков.
struct HomeBlocksView: View {
    @AppStorage("homeBlocks") private var raw = ""

    var body: some View {
        let layout = HomeBlock.layout(from: raw)
        SetScreen(title: "Главный экран") {
            SetGroup(footer: "Стрелками меняется порядок. Шапка и сводка дня остаются всегда.") {
                ForEach(Array(layout.enumerated()), id: \.offset) { index, item in
                    if index > 0 { SetDivider() }
                    HStack(spacing: DS.s8) {
                        SetRow(icon: item.block.icon, color: item.visible ? DS.accent : DS.gray, title: item.block.title, subtitle: item.block.subtitle) {
                            Toggle("", isOn: Binding(
                                get: { item.visible },
                                set: { on in set(item.block, visible: on) }
                            ))
                            .labelsHidden().tint(DS.accent)
                        }
                        VStack(spacing: 0) {
                            arrow("chevron.up", enabled: index > 0) { move(index, by: -1) }
                            arrow("chevron.down", enabled: index < layout.count - 1) { move(index, by: 1) }
                        }
                        .padding(.trailing, DS.s8)
                    }
                }
            }
            SetGroup {
                Button { withAnimation(DS.Motion.tap) { raw = "" } } label: {
                    SetRow(icon: "arrow.counterclockwise", color: DS.gray, title: "Вернуть как было") { EmptyView() }
                }
                .buttonStyle(PressStyle())
            }
        }
        .sensoryFeedback(.selection, trigger: raw)
    }

    private func arrow(_ name: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 12, weight: .bold))
                .foregroundStyle(enabled ? DS.ink : DS.inkSoft.opacity(0.35))
                .frame(width: 30, height: 24)
        }
        .disabled(!enabled)
    }

    private func move(_ index: Int, by delta: Int) {
        var l = HomeBlock.layout(from: raw)
        let target = index + delta
        guard l.indices.contains(index), l.indices.contains(target) else { return }
        withAnimation(DS.Motion.move) { l.swapAt(index, target); raw = HomeBlock.raw(from: l) }
    }

    private func set(_ block: HomeBlock, visible: Bool) {
        var l = HomeBlock.layout(from: raw)
        if let i = l.firstIndex(where: { $0.block == block }) { l[i].visible = visible }
        withAnimation(DS.Motion.tap) { raw = HomeBlock.raw(from: l) }
    }
}
