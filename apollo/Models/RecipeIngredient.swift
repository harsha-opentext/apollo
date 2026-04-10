import Foundation
import SwiftData

@Model
final class RecipeIngredient {
    var id: UUID
    var name: String
    var baseAmount: Double
    var unit: String
    var caloriesPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double
    var isAnchor: Bool
    var rangeMinPct: Double
    var rangeMaxPct: Double

    var recipe: Recipe?

    init(
        name: String,
        baseAmount: Double,
        unit: String = "g",
        caloriesPer100g: Double,
        proteinPer100g: Double,
        carbsPer100g: Double,
        fatPer100g: Double,
        isAnchor: Bool = false,
        rangeMinPct: Double = 50,
        rangeMaxPct: Double = 150
    ) {
        self.id = UUID()
        self.name = name
        self.baseAmount = baseAmount
        self.unit = unit
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.carbsPer100g = carbsPer100g
        self.fatPer100g = fatPer100g
        self.isAnchor = isAnchor
        self.rangeMinPct = rangeMinPct
        self.rangeMaxPct = rangeMaxPct
    }

    // MARK: - Computed properties at base amount

    var caloriesAtBase: Double {
        (baseAmount / 100.0) * caloriesPer100g
    }

    var proteinAtBase: Double {
        (baseAmount / 100.0) * proteinPer100g
    }

    var carbsAtBase: Double {
        (baseAmount / 100.0) * carbsPer100g
    }

    var fatAtBase: Double {
        (baseAmount / 100.0) * fatPer100g
    }

    // MARK: - Scaled values

    func scaledAmount(factor: Double) -> Double {
        baseAmount * factor
    }

    func scaledCalories(factor: Double) -> Double {
        caloriesAtBase * factor
    }

    func scaledProtein(factor: Double) -> Double {
        proteinAtBase * factor
    }

    func scaledCarbs(factor: Double) -> Double {
        carbsAtBase * factor
    }

    func scaledFat(factor: Double) -> Double {
        fatAtBase * factor
    }
}

// MARK: - Supported units

extension RecipeIngredient {
    static let supportedUnits = ["g", "ml", "tsp", "tbsp", "piece"]
}
