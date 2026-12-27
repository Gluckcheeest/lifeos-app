import Foundation
import SwiftData

/// Итог дня по шагам: копится в приложении, чтобы награды и рекорды не зависели от недельного окна счётчика.
@Model
final class StepDay {
    var id: UUID = UUID()
    var dayKey: String = ""
    var date: Date = Date()
    var steps: Int = 0
    var distance: Double = 0

    init() {}
}
