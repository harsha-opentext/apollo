import Foundation
import SwiftData

/// A row in a recipe: which ingredient, how much, and whether it's the anchor.
/// Macros are derived from the Ingredient library entry.
@Model
final class RecipeItem {
    var id: UUID
    var amount: Double       // in ingredient's defaultUnit
    var isAnchor: Bool
    var sortOrder: Int
    var rangeMinPct: Double  // optimizer lower bound (% of this amount)
    var rangeMaxPct: Double  // optimizer upper bound (% of this amount)

    var recipe: Recipe?
    var ingredient: Ingredient?

    init(
        ingredient: Ingredient,
        amount: Double,
        isAnchor: Bool = false,
        sortOrder: Int = 0,
        rangeMinPct: Double = 50,
        rangeMaxPct: Double = 150
    ) {
        self.id = UUID()
        self.ingredient = ingredient
        self.amount = amount
        self.isAnchor = isAnchor
        self.sortOrder = sortOrder
        self.rangeMinPct = rangeMinPct
        self.rangeMaxPct = rangeMaxPct
    }

    // MARK: - Derived nutrition at this item's amount

    var caloriesAtBase: Double { ingredient?.calories(for: amount) ?? 0 }
    var proteinAtBase: Double  { ingredient?.protein(for: amount) ?? 0 }
    var carbsAtBase: Double    { ingredient?.carbs(for: amount) ?? 0 }
    var fatAtBase: Double      { ingredient?.fat(for: amount) ?? 0 }

    var displayName: String { ingredient?.name ?? "Unknown Ingredient" }
    var unit: String        { ingredient?.defaultUnit ?? "g" }

    // MARK: - Scaled values

    func scaledAmount(factor: Double) -> Double    { amount * factor }
    func scaledCalories(factor: Double) -> Double  { caloriesAtBase * factor }
    func scaledProtein(factor: Double) -> Double   { proteinAtBase * factor }
    func scaledCarbs(factor: Double) -> Double     { carbsAtBase * factor }
    func scaledFat(factor: Double) -> Double       { fatAtBase * factor }
}
