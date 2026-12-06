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

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.client)
    var tasks: [TaskItem] = []

    @Relationship(deleteRule: .nullify, inverse: \FileItem.client)
    var files: [FileItem] = []

    @Relationship(deleteRule: .nullify, inverse: \ClientReview.client)
    var reviews: [ClientReview] = []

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
        payments.filter { $0.status == .paid }.reduce(0) { $0 + $1.amount }
    }
}

/// Оплата клиента: вид, статус, тег, срок (Notion «Оплаты»).
@Model
final class Payment {
    var id: UUID
    var title: String = ""
    var amount: Double
    var date: Date
    var note: String
    var kindRaw: String = PaymentKind.full.rawValue
    var statusRaw: String = PaymentStatus.paid.rawValue
    var tag: String = ""
    var dueDate: Date?
    var isArchived: Bool = false
    var client: Client?

    init(amount: Double, date: Date = .now, note: String = "", client: Client? = nil) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.note = note
        self.client = client
    }

    var kind: PaymentKind {
        get { PaymentKind(rawValue: kindRaw) ?? .full }
        set { kindRaw = newValue.rawValue }
    }

    var status: PaymentStatus {
        get { PaymentStatus(rawValue: statusRaw) ?? .paid }
        set { statusRaw = newValue.rawValue }
    }

    var isOverdue: Bool {
        guard status != .paid, let dueDate else { return false }
        return dueDate < Calendar.current.startOfDay(for: .now)
    }

    var displayTitle: String {
        if !title.isEmpty { return title }
        if !note.isEmpty { return note }
        return kind.title
    }
}

enum PaymentKind: String, CaseIterable, Identifiable {
    case wayforpay, prepay, full, second, extra
    var id: String { rawValue }
    var title: String {
        switch self {
        case .wayforpay: return "Wayforpay"
        case .prepay: return "Предоплата"
        case .full: return "Полная"
        case .second: return "Вторая"
        case .extra: return "Доплата"
        }
    }
}

enum PaymentStatus: String, CaseIterable, Identifiable {
    case unpaid, planned, inProgress, paid
    var id: String { rawValue }
    var title: String {
        switch self {
        case .unpaid: return "Не оплачено"
        case .planned: return "Запланировано"
        case .inProgress: return "В процессе"
        case .paid: return "Оплачено"
        }
    }
}

/// Отзыв клиента: 5 вопросов, источник, статус (Notion «Отзывы»).
@Model
final class ClientReview {
    var id: UUID
    var title: String = ""
    static let questions = ["Запрос, с которым обратился клиент", "Что было сделано", "Результат для клиента", "Что понравилось в работе", "Что можно улучшить"]

    var q1: String = ""
    var q2: String = ""
    var q3: String = ""
    var q4: String = ""
    var q5: String = ""
    var sourcesRaw: String = ""
    var statusRaw: String = ReviewStatus.new.rawValue
    var createdAt: Date
    var client: Client?

    init(title: String = "", client: Client? = nil) {
        self.id = UUID()
        self.title = title
        self.client = client
        self.createdAt = .now
    }

    var status: ReviewStatus {
        get { ReviewStatus(rawValue: statusRaw) ?? .new }
        set { statusRaw = newValue.rawValue }
    }

    var sources: [String] {
        get { sourcesRaw.split(separator: ",").map(String.init) }
        set { sourcesRaw = newValue.joined(separator: ",") }
    }

    var answers: [String] { [q1, q2, q3, q4, q5] }

    var preview: String { answers.first(where: { !$0.isEmpty }) ?? "" }
}

enum ReviewStatus: String, CaseIterable, Identifiable {
    case new, published, archive
    var id: String { rawValue }
    var title: String {
        switch self {
        case .new: return "Новый"
        case .published: return "Опубликовано"
        case .archive: return "Архив"
        }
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

    /// Статусы, как в Notion: Новый, Лист ожидания, В процессе (+ Завершено).
    static let visible: [ClientStatus] = [.newLead, .onHold, .active, .completed]

    var group: StatusGroup {
        switch self {
        case .newLead, .contacted, .qualified: return .notStarted
        case .proposalSent, .negotiation, .active, .onHold: return .inProgress
        case .completed, .lost: return .complete
        }
    }

    var title: String {
        switch self {
        case .newLead: return "Новый"
        case .contacted: return "Связались"
        case .qualified: return "Квалифицирован"
        case .proposalSent: return "Предложение отправлено"
        case .negotiation: return "Переговоры"
        case .active: return "В процессе"
        case .completed: return "Завершено"
        case .onHold: return "Лист ожидания"
        case .lost: return "Потерян"
        }
    }
}
