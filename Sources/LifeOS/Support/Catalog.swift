import SwiftUI

/// Справочники из Notion-шаблона: настроения (6 цветовых групп),
/// энергия 1–5, теги задач.

enum MoodGroup: Int, CaseIterable, Identifiable {
    case positive = 1, focus, neutral, heavy, negative, physical
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .positive: return "Позитивные"
        case .focus: return "Фокус и продуктивность"
        case .neutral: return "Нейтральные"
        case .heavy: return "Тяжёлые"
        case .negative: return "Негативные"
        case .physical: return "Физическое состояние"
        }
    }

    var color: Color {
        switch self {
        case .positive: return DS.green
        case .focus: return DS.blue
        case .neutral: return DS.yellow
        case .heavy: return DS.gray
        case .negative: return DS.red
        case .physical: return DS.brown
        }
    }
}

struct MoodOption: Identifiable, Hashable {
    let name: String
    let emoji: String
    let group: MoodGroup
    var id: String { name }
    var label: String { "\(emoji) \(name.capitalized)" }

    static let all: [MoodOption] = [
        .init(name: "РАДОСТЬ", emoji: "😊", group: .positive),
        .init(name: "СПОКОЙСТВИЕ", emoji: "😌", group: .positive),
        .init(name: "ВДОХНОВЕНИЕ", emoji: "✨", group: .positive),
        .init(name: "БЛАГОДАРНОСТЬ", emoji: "🙏", group: .positive),
        .init(name: "УДОВЛЕТВОРЕНИЕ", emoji: "🙂", group: .positive),
        .init(name: "СЧАСТЬЕ", emoji: "😄", group: .positive),
        .init(name: "ЛЮБОВЬ", emoji: "🥰", group: .positive),
        .init(name: "ВОСТОРГ", emoji: "🤩", group: .positive),
        .init(name: "ГОРДОСТЬ", emoji: "🦋", group: .positive),
        .init(name: "ЛЁГКОСТЬ", emoji: "🌸", group: .positive),
        .init(name: "НАДЕЖДА", emoji: "🌱", group: .positive),
        .init(name: "ЭЙФОРИЯ", emoji: "🌟", group: .positive),
        .init(name: "СОСРЕДОТОЧЕННОСТЬ", emoji: "🎯", group: .focus),
        .init(name: "ПРОДУКТИВНОСТЬ", emoji: "🚀", group: .focus),
        .init(name: "МОТИВАЦИЯ", emoji: "💪", group: .focus),
        .init(name: "РЕШИМОСТЬ", emoji: "🔥", group: .focus),
        .init(name: "ЯСНОСТЬ", emoji: "💡", group: .focus),
        .init(name: "ТВОРЧЕСТВО", emoji: "🎨", group: .focus),
        .init(name: "РАССЕЯННОСТЬ", emoji: "🌫️", group: .neutral),
        .init(name: "РАЗДУМЬЯ", emoji: "🤔", group: .neutral),
        .init(name: "НОСТАЛЬГИЯ", emoji: "🍂", group: .neutral),
        .init(name: "НЕОПРЕДЕЛЁННОСТЬ", emoji: "🌀", group: .neutral),
        .init(name: "ФРУСТРАЦИЯ", emoji: "😒", group: .neutral),
        .init(name: "ОДИНОЧЕСТВО", emoji: "🫥", group: .heavy),
        .init(name: "ГРУСТЬ", emoji: "😔", group: .heavy),
        .init(name: "УСТАЛОСТЬ", emoji: "🥱", group: .heavy),
        .init(name: "АПАТИЯ", emoji: "🌑", group: .heavy),
        .init(name: "МЕЛАНХОЛИЯ", emoji: "🤍", group: .heavy),
        .init(name: "РАЗДРАЖЕНИЕ", emoji: "😠", group: .negative),
        .init(name: "ТРЕВОЖНОСТЬ", emoji: "😬", group: .negative),
        .init(name: "СТРЕСС", emoji: "😵‍💫", group: .negative),
        .init(name: "ЗЛОСТЬ", emoji: "😤", group: .negative),
        .init(name: "РАЗОЧАРОВАНИЕ", emoji: "😞", group: .negative),
        .init(name: "ПАНИКА", emoji: "😰", group: .negative),
        .init(name: "ВИНА", emoji: "😣", group: .negative),
        .init(name: "НЕДОМОГАНИЕ", emoji: "🤒", group: .physical),
        .init(name: "БОЛЬ", emoji: "🤕", group: .physical),
        .init(name: "ИСТОЩЕНИЕ", emoji: "😩", group: .physical),
    ]

    static func find(_ name: String) -> MoodOption? { all.first { $0.name == name } }
}

enum EnergyLevel {
    static let all: [(value: Int, emoji: String, title: String)] = [
        (1, "💤", "Нет сил"),
        (2, "🪫", "Мало"),
        (3, "🔅", "Нормально"),
        (4, "🔆", "Бодро"),
        (5, "⚡", "Заряд"),
    ]
    static func emoji(_ v: Int?) -> String { all.first { $0.value == v }?.emoji ?? "–" }
}

enum TaskTag {
    static let all: [(name: String, color: Color)] = [
        ("ФИНАНСЫ", DS.red),
        ("ДРУЗЬЯ", DS.green),
        ("ЗВОНОК", DS.gray),
        ("ПЛАНИРОВАНИЕ", DS.pink),
        ("ЛИЧНОЕ", DS.yellow),
        ("РАБОТА", DS.blue),
    ]
    static func color(_ name: String) -> Color { all.first { $0.name == name }?.color ?? DS.inkSoft }
}
