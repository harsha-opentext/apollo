import SwiftUI
import SwiftData

struct PlaybookView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PlayableRecipe.name) private var recipes: [PlayableRecipe]

    @State private var showCreate = false
    @State private var recipeToDelete: PlayableRecipe?

    var body: some View {
        Group {
            if recipes.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(recipes) { recipe in
                        NavigationLink(destination: PlayableRecipeDetailView(recipe: recipe)) {
                            PlaybookRowView(recipe: recipe)
                        }
                    }
                    .onDelete(perform: deleteRecipes)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Playbook")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCreate = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showCreate) {
            CreatePlayableRecipeView()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "play.circle")
                .font(.system(size: 56))
                .foregroundStyle(.orange.opacity(0.6))
            Text("No Playable Recipes")
                .font(.title3.weight(.semibold))
            Text("Create a step-by-step recipe with timers.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showCreate = true
            } label: {
                Label("New Playable Recipe", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.orange.gradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding()
    }

    private func deleteRecipes(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(recipes[index])
        }
    }
}

private struct PlaybookRowView: View {
    let recipe: PlayableRecipe

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(recipe.name)
                .font(.headline)
            HStack(spacing: 12) {
                Label("\(recipe.steps.count) steps", systemImage: "list.number")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if recipe.totalCalories > 0 {
                    Label("\(Int(recipe.totalCalories)) kcal", systemImage: "flame")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                let timedSteps = recipe.steps.filter { $0.hasTimer }.count
                if timedSteps > 0 {
                    Label("\(timedSteps) timer\(timedSteps == 1 ? "" : "s")", systemImage: "timer")
                        .font(.caption)
                        .foregroundStyle(.blue)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        PlaybookView()
    }
    .modelContainer(for: [PlayableRecipe.self, PlayableStep.self, PlayableRecipeIngredient.self], inMemory: true)
}
