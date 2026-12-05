import Foundation
import SwiftData

/// "Клиенты / CRM" (ТЗ §4.4) — optional module, hidden behind a feature
/// toggle in Settings for users without client work.
@Model
final class Client {
    var id: UUID
    var name: String
    var email: String
    var telegram: String
    var statusRaw: String
    var source: String
    var request: String
    var service: String
    var startDate: Date?
    var nextContactDate: Date?
    var endDate: Date?
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Payment.client)
    var payments: [Payment] = []

    init(
        name: String,
        email: String = "",
        telegram: String = "",
        status: ClientStatus = .newLead,
        source: String = "",
        request: String = "",
        service: String = ""
    ) {
        self.id = UUID()
        self.name = name
        self.email = email
        self.telegram = telegram
        self.statusRaw = status.rawValue
        self.source = source
        self.request = request
        self.service = service
        self.createdAt = .now
    }

    var status: ClientStatus {
        get { ClientStatus(rawValue: statusRaw) ?? .newLead }
        set { statusRaw = newValue.rawValue }
    }

    /// "Деньги" (ТЗ §4.4) — rollup sum of linked payments.
    var totalPaid: Double {
        payments.reduce(0) { $0 + $1.amount }
    }
}

/// A single payment linked to a client, backing the "Деньги" rollup.
@Model
final class Payment {
    var id: UUID
    var amount: Double
    var date: Date
    var note: String
    var client: Client?

    init(amount: Double, date: Date = .now, note: String = "", client: Client? = nil) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.note = note
        self.client = client
    }
}

/// 9 options per ТЗ §4.4 ("Статус, 9 опций") — a standard sales-pipeline set.
enum ClientStatus: String, Codable, CaseIterable, Identifiable {
    case newLead
    case contacted
    case qualified
    case proposalSent
    case negotiation
    case active
    case completed
    case onHold
    case lost

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .newLead, .contacted, .qualified: return .notStarted
        case .proposalSent, .negotiation, .active, .onHold: return .inProgress
        case .completed, .lost: return .complete
        }
    }

    var title: String {
        switch self {
        case .newLead: return "Новый лид"
        case .contacted: return "Связались"
        case .qualified: return "Квалифицирован"
        case .proposalSent: return "Предложение отправлено"
        case .negotiation: return "Переговоры"
        case .active: return "В работе"
        case .completed: return "Завершено"
        case .onHold: return "На паузе"
        case .lost: return "Потерян"
        }
    }
}
