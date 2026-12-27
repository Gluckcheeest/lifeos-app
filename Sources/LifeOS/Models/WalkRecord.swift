import Foundation
import SwiftData

/// Прогулка человека: время, дистанция и маршрут (сжатый список координат).
@Model
final class WalkRecord {
    var id: UUID = UUID()
    var date: Date = Date()
    var minutes: Int = 0
    var distance: Double = 0
    @Attribute(.externalStorage) var routeData: Data? = nil

    init() {}
}
