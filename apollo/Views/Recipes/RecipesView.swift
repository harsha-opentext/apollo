import SwiftUI
import SwiftData

struct RecipesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    @State private var selectedTab = 0
    @State private var searchText = ""
    @State private var sortByLastUsed = false
    @State private var showingCreateRecipe = false
    @State private var showingImport = false

    private var filteredRecipes: [Recipe] {
        let base = searchText.isEmpty ? recipes : recipes.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
        if sortByLastUsed {
            return base.sorted {
                ($0.lastUsedDate ?? .distantPast) > ($1.lastUsedDate ?? .distantPast)
            }
        }
        return base.sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Segmented tab picker
                Picker("", selection: $selectedTab) {
                    Text("Recipes").tag(0)
                    Text("Ingredients").tag(1)
                    Text("Import").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if selectedTab == 0 {
                    recipesTab
                } else if selectedTab == 1 {
                    NavigationStack { IngredientsLibraryView() }
                } else {
                    NavigationStack { RecipeCSVImportView() }
                }
            }
            .navigationTitle("Cookbook")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if selectedTab == 0 {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            sortByLastUsed.toggle()
                        } label: {
                            Image(systemName: sortByLastUsed ? "clock" : "textformat.abc")
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button { showingCreateRecipe = true } label: { Image(systemName: "plus") }
                    }
                }
            }
            .sheet(isPresented: $showingCreateRecipe) {
                CreateRecipeView()
            }
        }
    }

    // MARK: - Recipes tab

    private var recipesTab: some View {
        Group {
            if recipes.isEmpty {
                ContentUnavailableView {
                    Label("No Recipes Yet", systemImage: "book.closed")
                } description: {
                    Text("Add a recipe or import from CSV.")
                } actions: {
                    Button("Add Recipe") { showingCreateRecipe = true }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(filteredRecipes) { recipe in
                        NavigationLink {
                            RecipeDetailView(recipe: recipe)
                        } label: {
                            RecipeRowView(recipe: recipe)
                        }
                    }
                    .onDelete(perform: deleteRecipes)
                }
                .searchable(text: $searchText, prompt: "Search recipes")
            }
        }
    }

    private func deleteRecipes(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filteredRecipes[index])
        }
    }
}

// MARK: - Recipe Row

private struct RecipeRowView: View {
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(recipe.name)
                .font(.headline)

            HStack(spacing: 12) {
                Text("\(Int(recipe.totalCalories)) kcal")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if recipe.totalProtein > 0 || recipe.totalCarbs > 0 || recipe.totalFat > 0 {
                    HStack(spacing: 6) {
                        macroBadge("P", value: recipe.totalProtein, color: .blue)
                        macroBadge("C", value: recipe.totalCarbs, color: .orange)
                        macroBadge("F", value: recipe.totalFat, color: .pink)
                    }
                }
            }

            if let lastUsed = recipe.lastUsedDate {
                Text("Used \(lastUsed.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
    }

    private func macroBadge(_ label: String, value: Double, color: Color) -> some View {
        Text("\(label) \(Int(value))g")
            .font(.caption2.bold())
            .foregroundStyle(color)
    }
}

#Preview {
    RecipesView()
        .modelContainer(for: [Recipe.self, RecipeItem.self, Ingredient.self], inMemory: true)
}
