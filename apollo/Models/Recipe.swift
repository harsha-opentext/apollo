import Foundation
import SwiftData

@Model
final class Recipe {
    var id: UUID
    var name: String
    var recipeDescription: String
    var createdAt: Date
    var lastUsedDate: Date?

    @Relationship(deleteRule: .cascade, inverse: \RecipeItem.recipe)
    var items: [RecipeItem] = []

    init(name: String, recipeDescription: String = "") {
        self.id = UUID()
        self.name = name
        self.recipeDescription = recipeDescription
        self.createdAt = Date()
        self.lastUsedDate = nil
    }

    // MARK: - Sorted items

    var sortedItems: [RecipeItem] {
        items.sorted { lhs, rhs in
            if lhs.isAnchor != rhs.isAnchor { return lhs.isAnchor }
            return lhs.sortOrder < rhs.sortOrder
        }
    }

    // MARK: - Totals at base serving

    var totalCalories: Double { items.reduce(0) { $0 + $1.caloriesAtBase } }
    var totalProtein: Double  { items.reduce(0) { $0 + $1.proteinAtBase } }
    var totalCarbs: Double    { items.reduce(0) { $0 + $1.carbsAtBase } }
    var totalFat: Double      { items.reduce(0) { $0 + $1.fatAtBase } }

    // MARK: - Scaling

    func scaleFactor(for targetCalories: Double) -> Double {
        guard totalCalories > 0 else { return 1.0 }
        return targetCalories / totalCalories
    }

    func scaledProtein(for targetCalories: Double) -> Double {
        totalProtein * scaleFactor(for: targetCalories)
    }

    func scaledCarbs(for targetCalories: Double) -> Double {
        totalCarbs * scaleFactor(for: targetCalories)
    }

    func scaledFat(for targetCalories: Double) -> Double {
        totalFat * scaleFactor(for: targetCalories)
    }
}
