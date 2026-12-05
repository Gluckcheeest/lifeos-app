import Foundation
import SwiftData

/// "Личный ассистент" (ТЗ §3.4) — a singleton profile record that powers the
/// Dashboard tab. There should only ever be one row; `DashboardView` fetches
/// it with a query limited to 1 and creates it on first launch if missing.
@Model
final class PersonalAssistant {
    var id: UUID
    var name: String
    var quote: String
    var createdAt: Date

    init(name: String = "", quote: String = "") {
        self.id = UUID()
        self.name = name
        self.quote = quote
        self.createdAt = .now
    }
}
