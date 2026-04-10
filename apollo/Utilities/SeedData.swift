import Foundation
import SwiftData

// MARK: - Seed Data
// Parses Resources/seed_recipes.csv using the same format as RecipeCSVImportView,
// then inserts all ingredients and recipes on first app launch.
// Guarded by a UserDefaults flag so it runs only once.

enum SeedData {

    static func seedIfNeeded(context: ModelContext) {
        let key = "recipeSeedV1Done"
        guard !UserDefaults.standard.bool(forKey: key) else { return }

        guard let url = Bundle.main.url(forResource: "seed_recipes", withExtension: "csv"),
              let csvText = try? String(contentsOf: url, encoding: .utf8) else {
            // CSV not found in bundle — skip silently (won't block the app)
            return
        }

        let parser = RecipeCSVParser(
            csvText: csvText,
            existingIngredients: [],
            existingRecipes: [],
            modelContext: context
        )
        _ = parser.parse()

        UserDefaults.standard.set(true, forKey: key)
    }
}
