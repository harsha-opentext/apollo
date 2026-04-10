import Foundation
import SwiftData

@Model
final class WeightEntry {
    var id: UUID
    var weightKg: Double
    var date: Date
    var timestamp: Date

    init(weightKg: Double, date: Date, timestamp: Date = Date()) {
        self.id = UUID()
        self.weightKg = weightKg
        self.date = date
        self.timestamp = timestamp
    }
}
