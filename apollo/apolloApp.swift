//
//  apolloApp.swift
//  apollo
//
//  Created by Harsha T M on 07/04/26.
//

import SwiftUI
import SwiftData

@main
struct apolloApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            CalorieEntry.self,
            WeightEntry.self,
            Recipe.self,
            RecipeIngredient.self,
            Ingredient.self,
            RecipeItem.self,
            PlayableRecipe.self,
            PlayableStep.self,
            PlayableRecipeIngredient.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .onAppear {
                    refreshWidgetData()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                    refreshWidgetData()
                }
        }
        .modelContainer(sharedModelContainer)
    }

    @MainActor
    private func refreshWidgetData() {
        let context = sharedModelContainer.mainContext
        let budget = UserDefaults.standard.integer(forKey: "dailyCalorieBudget")
        let effectiveBudget = budget > 0 ? budget : 2000
        if let entries = try? context.fetch(FetchDescriptor<CalorieEntry>()) {
            WidgetDataStore.refresh(entries: entries, budget: effectiveBudget)
        }
    }
}
