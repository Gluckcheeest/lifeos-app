import SwiftUI

/// Блоки главного экрана: порядок и видимость хранятся одной строкой «id:1,id:0».
enum HomeBlock: String, CaseIterable, Identifiable {
    case overdue, today, habits, mood, pets, life, goals, ideas, shortcuts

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

/// Экран «Главный экран»: перетаскивание блоков и включение/выключение.
struct HomeBlocksView: View {
    @AppStorage("homeBlocks") private var raw = ""

    var body: some View {
        let layout = HomeBlock.layout(from: raw)
        List {
            Section {
                ForEach(layout, id: \.block.id) { item in
                    HStack(spacing: DS.s12) {
                        SetIcon(symbol: item.block.icon, color: item.visible ? DS.accent : DS.gray)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.block.title).font(.system(.body, weight: .medium))
                            Text(item.block.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Toggle("", isOn: Binding(
                            get: { item.visible },
                            set: { on in set(item.block, visible: on) }
                        ))
                        .labelsHidden()
                    }
                }
                .onMove { from, to in
                    var l = HomeBlock.layout(from: raw)
                    l.move(fromOffsets: from, toOffset: to)
                    raw = HomeBlock.raw(from: l)
                }
            } footer: {
                Text("Потяни за полоски справа, чтобы поменять порядок. Шапка и сводка дня остаются всегда.")
            }
            Section {
                Button("Вернуть как было") { raw = "" }
            }
        }
        .environment(\.editMode, .constant(.active))
        .glassForm()
        .navigationTitle("Главный экран")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func set(_ block: HomeBlock, visible: Bool) {
        var l = HomeBlock.layout(from: raw)
        if let i = l.firstIndex(where: { $0.block == block }) { l[i].visible = visible }
        raw = HomeBlock.raw(from: l)
    }
}
