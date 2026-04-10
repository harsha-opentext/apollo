import Foundation
import SwiftData

@Model
final class PlayableRecipe {
    var id: UUID
    var name: String
    var recipeDescription: String
    var createdAt: Date
    var lastUsedDate: Date?

    @Relationship(deleteRule: .cascade, inverse: \PlayableRecipeIngredient.recipe)
    var ingredients: [PlayableRecipeIngredient] = []

    @Relationship(deleteRule: .cascade, inverse: \PlayableStep.recipe)
    var steps: [PlayableStep] = []

    init(name: String, recipeDescription: String = "") {
        self.id = UUID()
        self.name = name
        self.recipeDescription = recipeDescription
        self.createdAt = Date()
        self.lastUsedDate = nil
    }

    var sortedIngredients: [PlayableRecipeIngredient] {
        ingredients.sorted { $0.sortOrder < $1.sortOrder }
    }

    var sortedSteps: [PlayableStep] {
        steps.sorted { $0.sortOrder < $1.sortOrder }
    }

    var totalCalories: Double { ingredients.reduce(0) { $0 + $1.calories } }
    var totalProtein: Double  { ingredients.reduce(0) { $0 + $1.protein } }
    var totalCarbs: Double    { ingredients.reduce(0) { $0 + $1.carbs } }
    var totalFat: Double      { ingredients.reduce(0) { $0 + $1.fat } }
}
