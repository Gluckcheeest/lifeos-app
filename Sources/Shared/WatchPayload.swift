import Foundation

/// Дело на часах: привычка дня или дело по питомцу.
struct WatchItem: Codable, Identifiable, Hashable {
    var id: String
    /// «Привычки» или «Питомцы»
    var group: String
    var title: String
    var detail: String
    var icon: String
    var done: Bool
}

/// Снимок для Apple Watch: телефон шлёт его через WatchConnectivity.
struct WatchPayload: Codable {
    var items: [WatchItem]
    var updatedAt: Date

    static let empty = WatchPayload(items: [], updatedAt: .distantPast)
    static let contextKey = "payload"
    static let toggleKey = "toggle"
}
