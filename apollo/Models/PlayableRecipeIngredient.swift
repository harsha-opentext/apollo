import Foundation
import SwiftData

@Model
final class PlayableRecipeIngredient {
    var id: UUID
    var ingredientID: UUID?      // link back to Ingredient library (for edit restore)
    var name: String
    var amount: Double
    var unit: String
    // Per-100g values stored so amount can be changed without losing accuracy
    var caloriesPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double
    // Computed totals at stored amount (cached for quick display)
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var sortOrder: Int

    var recipe: PlayableRecipe?

    init(
        ingredientID: UUID? = nil,
        name: String,
        amount: Double,
        unit: String = "g",
        caloriesPer100g: Double = 0,
        proteinPer100g: Double = 0,
        carbsPer100g: Double = 0,
        fatPer100g: Double = 0,
        sortOrder: Int = 0
    ) {
        self.id = UUID()
        self.ingredientID = ingredientID
        self.name = name
        self.amount = amount
        self.unit = unit
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.carbsPer100g = carbsPer100g
        self.fatPer100g = fatPer100g
        // Compute totals
        self.calories = (amount / 100.0) * caloriesPer100g
        self.protein  = (amount / 100.0) * proteinPer100g
        self.carbs    = (amount / 100.0) * carbsPer100g
        self.fat      = (amount / 100.0) * fatPer100g
        self.sortOrder = sortOrder
    }
}
