import SwiftUI
import SwiftData

struct RecipeDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var recipe: Recipe

    @State private var showingScaleAndLog = false
    @State private var showingEdit = false
    @State private var showingDeleteConfirm = false

    var body: some View {
        List {
            // Description
            if !recipe.recipeDescription.isEmpty {
                Section {
                    Text(recipe.recipeDescription)
                        .foregroundStyle(.secondary)
                }
            }

            // Ingredients
            Section("Ingredients") {
                if recipe.items.isEmpty {
                    Text("No ingredients added yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(recipe.sortedItems) { item in
                        IngredientRowView(item: item)
                    }
                }
            }

            // Nutrition summary at base
            Section("Nutrition at Base Serving") {
                NutritionSummaryRow(
                    calories: recipe.totalCalories,
                    protein: recipe.totalProtein,
                    carbs: recipe.totalCarbs,
                    fat: recipe.totalFat
                )
            }

            // Danger zone
            Section {
                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Label("Delete Recipe", systemImage: "trash")
                }
            }
        }
        .navigationTitle(recipe.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edit") {
                    showingEdit = true
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                showingScaleAndLog = true
            } label: {
                Label("Use Recipe", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.orange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
            .disabled(recipe.items.isEmpty || recipe.totalCalories <= 0)
        }
        .sheet(isPresented: $showingScaleAndLog) {
            ScaleAndLogView(recipe: recipe)
        }
        .sheet(isPresented: $showingEdit) {
            CreateRecipeView(editingRecipe: recipe)
        }
        .confirmationDialog(
            "Delete \"\(recipe.name)\"?",
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Recipe", role: .destructive) {
                modelContext.delete(recipe)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
    }
}

// MARK: - Ingredient Row

private struct IngredientRowView: View {
    let item: RecipeItem

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.displayName)
                        .font(.subheadline)
                    if item.isAnchor {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
                Text("\(formattedAmount(item.amount)) \(item.unit)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Int(item.caloriesAtBase)) kcal")
                    .font(.caption.bold())
                HStack(spacing: 6) {
                    Text("P\(String(format: "%.1f", item.proteinAtBase))")
                        .foregroundStyle(.blue)
                    Text("C\(String(format: "%.1f", item.carbsAtBase))")
                        .foregroundStyle(.orange)
                    Text("F\(String(format: "%.1f", item.fatAtBase))")
                        .foregroundStyle(.pink)
                }
                .font(.caption2)
            }
        }
        .padding(.vertical, 2)
    }

    private func formattedAmount(_ amount: Double) -> String {
        amount.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(amount))
            : String(format: "%.1f", amount)
    }
}

// MARK: - Nutrition Summary Row

struct NutritionSummaryRow: View {
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double

    var body: some View {
        HStack(spacing: 0) {
            nutrientCell(label: "Calories", value: "\(Int(calories))", unit: "kcal", color: .primary)
            Divider()
            nutrientCell(label: "Protein", value: String(format: "%.1f", protein), unit: "g", color: .blue)
            Divider()
            nutrientCell(label: "Carbs", value: String(format: "%.1f", carbs), unit: "g", color: .orange)
            Divider()
            nutrientCell(label: "Fat", value: String(format: "%.1f", fat), unit: "g", color: .pink)
        }
        .frame(maxWidth: .infinity)
    }

    private func nutrientCell(label: String, value: String, unit: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold())
                .foregroundStyle(color)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

#Preview {
    let recipe = Recipe(name: "Palak Paneer", recipeDescription: "Creamy spinach curry with paneer")
    return NavigationStack {
        RecipeDetailView(recipe: recipe)
    }
    .modelContainer(for: [Recipe.self, RecipeItem.self, Ingredient.self], inMemory: true)
}
