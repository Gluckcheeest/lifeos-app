import Foundation
import SwiftData

/// Взвешивание: вес в килограммах на дату.
@Model
final class WeightEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    var kg: Double = 0
    var note: String = ""

    init() {}
}
