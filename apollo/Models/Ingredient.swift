import Foundation
import SwiftData

/// A reusable ingredient in the library.
/// Macros and calories live here — recipes reference these by name for display
/// but store their own amount (via RecipeItem).
@Model
final class Ingredient {
    var id: UUID
    var name: String
    var caloriesPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double
    var defaultUnit: String
    var createdAt: Date

    // Back-reference: which recipe items use this ingredient
    @Relationship(inverse: \RecipeItem.ingredient)
    var recipeItems: [RecipeItem] = []

    init(
        name: String,
        caloriesPer100g: Double,
        proteinPer100g: Double,
        carbsPer100g: Double,
        fatPer100g: Double,
        defaultUnit: String = "g"
    ) {
        self.id = UUID()
        self.name = name
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.carbsPer100g = carbsPer100g
        self.fatPer100g = fatPer100g
        self.defaultUnit = defaultUnit
        self.createdAt = Date()
    }

    // Nutrition at a given amount (in the ingredient's unit, assumed grams)
    func calories(for amount: Double) -> Double { (amount / 100.0) * caloriesPer100g }
    func protein(for amount: Double) -> Double  { (amount / 100.0) * proteinPer100g }
    func carbs(for amount: Double) -> Double    { (amount / 100.0) * carbsPer100g }
    func fat(for amount: Double) -> Double      { (amount / 100.0) * fatPer100g }

    static let supportedUnits = ["g", "ml", "tsp", "tbsp", "piece"]

    /// True if any recipe is referencing this ingredient — prevents deletion
    var isReferencedByRecipe: Bool {
        !recipeItems.isEmpty
    }
}
