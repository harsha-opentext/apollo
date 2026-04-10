import SwiftUI
import SwiftData

struct PlayableRecipeDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var recipe: PlayableRecipe

    @State private var showEdit = false
    @State private var showPlayer = false
    @State private var showDeleteConfirm = false

    var body: some View {
        List {
            // MARK: Header info
            if !recipe.recipeDescription.isEmpty {
                Section {
                    Text(recipe.recipeDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // MARK: Nutrition summary (if any macros set)
            if recipe.totalCalories > 0 {
                Section("Nutrition") {
                    HStack {
                        MacroChip(label: "Calories", value: recipe.totalCalories, unit: "kcal", color: .orange)
                        MacroChip(label: "Protein", value: recipe.totalProtein, unit: "g", color: .blue)
                        MacroChip(label: "Carbs", value: recipe.totalCarbs, unit: "g", color: .green)
                        MacroChip(label: "Fat", value: recipe.totalFat, unit: "g", color: .yellow)
                    }
                    .padding(.vertical, 4)
                }
            }

            // MARK: Ingredients
            if !recipe.ingredients.isEmpty {
                Section("Ingredients (\(recipe.ingredients.count))") {
                    ForEach(recipe.sortedIngredients) { ing in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ing.name)
                                    .font(.subheadline.weight(.medium))
                                Text("\(formatAmount(ing.amount)) \(ing.unit)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if ing.calories > 0 {
                                Text("\(Int(ing.calories)) kcal")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
            }

            // MARK: Steps
            if !recipe.steps.isEmpty {
                Section("Steps (\(recipe.steps.count))") {
                    ForEach(Array(recipe.sortedSteps.enumerated()), id: \.element.id) { idx, step in
                        HStack(alignment: .top, spacing: 12) {
                            // Step number badge
                            Text("\(idx + 1)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(Color.orange.gradient)
                                .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 4) {
                                Text(step.title)
                                    .font(.subheadline.weight(.medium))

                                if !step.stepDescription.isEmpty {
                                    Text(step.stepDescription)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                if step.hasTimer {
                                    Label(step.timerDisplayString, systemImage: "timer")
                                        .font(.caption)
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(recipe.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showEdit = true
                    } label: {
                        Label("Edit Recipe", systemImage: "pencil")
                    }

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete Recipe", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                showPlayer = true
            } label: {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Start Cooking")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.orange.gradient)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .disabled(recipe.steps.isEmpty)
        }
        .sheet(isPresented: $showEdit) {
            CreatePlayableRecipeView(editingRecipe: recipe)
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayableRecipePlayerView(recipe: recipe)
        }
        .confirmationDialog(
            "Delete \"\(recipe.name)\"?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                modelContext.delete(recipe)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func formatAmount(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(v))
            : String(format: "%.1f", v)
    }
}

// MARK: - Macro chip helper

private struct MacroChip: View {
    let label: String
    let value: Double
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(unit == "kcal" ? "\(Int(value))" : String(format: "%.0f", value))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    let recipe = PlayableRecipe(name: "Chicken Stir Fry", recipeDescription: "Quick and delicious.")
    return NavigationStack {
        PlayableRecipeDetailView(recipe: recipe)
    }
    .modelContainer(for: [PlayableRecipe.self, PlayableStep.self, PlayableRecipeIngredient.self], inMemory: true)
}
