import Foundation
import SwiftData

@Model
final class CalorieEntry {
    var id: UUID
    var food: String
    var calories: Double
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var healthScore: Int?
    var time: String
    var date: Date
    var timestamp: Date

    init(
        food: String,
        calories: Double,
        protein: Double? = nil,
        carbs: Double? = nil,
        fat: Double? = nil,
        healthScore: Int? = nil,
        time: String,
        date: Date,
        timestamp: Date = Date()
    ) {
        self.id = UUID()
        self.food = food
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.healthScore = healthScore
        self.time = time
        self.date = date
        self.timestamp = timestamp
    }
}
