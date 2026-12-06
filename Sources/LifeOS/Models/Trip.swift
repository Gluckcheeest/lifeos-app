import Foundation
import SwiftData

/// "Путешествия" (ТЗ §4.5).
@Model
final class Trip {
    var id: UUID
    var title: String
    var countries: String
    var statusRaw: String
    var startDate: Date?
    var endDate: Date?
    var budget: Double?
    var bookingURLString: String?
    var createdAt: Date
    @Attribute(.externalStorage) var coverData: Data?
    var ticketsURLString: String = ""
    /// Бюджет по статьям: «Название|сумма».
    var budgetLines: [String] = []
    /// Чек-листы: «1|текст» (взято) или «0|текст».
    var packThings: [String] = []
    var packDocs: [String] = []
    var placesText: String = ""
    var venuesText: String = ""
    /// Маршрут: [0] — дорога, далее дни.
    var itinerary: [String] = []
    /// Билеты и бронирования: «Название|ссылка».
    var ticketItems: [String] = []
    var bookingItems: [String] = []

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.trip)
    var tasks: [TaskItem] = []

    init(
        title: String,
        countries: String = "",
        status: TripStatus = .upcoming,
        startDate: Date? = nil,
        endDate: Date? = nil,
        budget: Double? = nil,
        bookingURLString: String? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.countries = countries
        self.statusRaw = status.rawValue
        self.startDate = startDate
        self.endDate = endDate
        self.budget = budget
        self.bookingURLString = bookingURLString
        self.createdAt = .now
    }

    var status: TripStatus {
        get { TripStatus(rawValue: statusRaw) ?? .upcoming }
        set { statusRaw = newValue.rawValue }
    }

    var bookingURL: URL? {
        bookingURLString.flatMap(URL.init(string:))
    }

    /// Days until departure — powers the "countdown" card (ТЗ §4.5).
    var daysUntilStart: Int? {
        guard let startDate else { return nil }
        let start = Calendar.current.startOfDay(for: startDate)
        let today = Calendar.current.startOfDay(for: .now)
        return Calendar.current.dateComponents([.day], from: today, to: start).day
    }
}

enum TripStatus: String, Codable, CaseIterable, Identifiable {
    case upcoming
    case inProgress
    case completed

    var id: String { rawValue }

    var group: StatusGroup {
        switch self {
        case .upcoming: return .notStarted
        case .inProgress: return .inProgress
        case .completed: return .complete
        }
    }

    var title: String {
        switch self {
        case .upcoming: return "Предстоящее"
        case .inProgress: return "В процессе"
        case .completed: return "Завершено"
        }
    }
}
