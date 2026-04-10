import SwiftUI
import SwiftData

struct IngredientsLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Ingredient.name) private var ingredients: [Ingredient]

    @State private var searchText = ""
    @State private var showingAdd = false
    @State private var editingIngredient: Ingredient? = nil
    @State private var showingBlockedDelete = false
    @State private var blockedIngredientName = ""

    private var filtered: [Ingredient] {
        searchText.isEmpty ? ingredients : ingredients.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        Group {
            if ingredients.isEmpty {
                ContentUnavailableView {
                    Label("No Ingredients", systemImage: "leaf")
                } description: {
                    Text("Add ingredients to your library. Recipes are built from these.")
                } actions: {
                    Button("Add Ingredient") { showingAdd = true }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(filtered) { ingredient in
                        IngredientLibraryRow(ingredient: ingredient)
                            .contentShape(Rectangle())
                            .onTapGesture { editingIngredient = ingredient }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    attemptDelete(ingredient)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
                .searchable(text: $searchText, prompt: "Search ingredients")
            }
        }
        .navigationTitle("Ingredients")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showingAdd) {
            EditIngredientView()
        }
        .sheet(item: $editingIngredient) { ing in
            EditIngredientView(editing: ing)
        }
        .alert("Cannot Delete", isPresented: $showingBlockedDelete) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("\"\(blockedIngredientName)\" is used in one or more recipes. Remove it from all recipes first.")
        }
    }

    private func attemptDelete(_ ingredient: Ingredient) {
        if ingredient.isReferencedByRecipe {
            blockedIngredientName = ingredient.name
            showingBlockedDelete = true
        } else {
            modelContext.delete(ingredient)
        }
    }
}

// MARK: - Ingredient row

private struct IngredientLibraryRow: View {
    let ingredient: Ingredient

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(ingredient.name)
                    .font(.headline)
                Spacer()
                Text("\(Int(ingredient.caloriesPer100g)) kcal/100\(ingredient.defaultUnit)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                macroBadge("P", value: ingredient.proteinPer100g, color: .blue)
                macroBadge("C", value: ingredient.carbsPer100g, color: .orange)
                macroBadge("F", value: ingredient.fatPer100g, color: .pink)
                if ingredient.isReferencedByRecipe {
                    Label("\(ingredient.recipeItems.count) recipe\(ingredient.recipeItems.count == 1 ? "" : "s")", systemImage: "link")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func macroBadge(_ label: String, value: Double, color: Color) -> some View {
        Text("\(label) \(String(format: "%.1f", value))g")
            .font(.caption2.bold())
            .foregroundStyle(color)
    }
}

// MARK: - Edit / Create ingredient sheet

struct EditIngredientView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var editing: Ingredient? = nil

    @State private var name = ""
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var carbsText = ""
    @State private var fatText = ""
    @State private var unit = "g"

    @State private var showingAlert = false
    @State private var alertMessage = ""

    // Persisted draft — only used when creating a new ingredient (not editing)
    @AppStorage("draft.ingredient.name") private var draftName = ""
    @AppStorage("draft.ingredient.calories") private var draftCalories = ""
    @AppStorage("draft.ingredient.protein") private var draftProtein = ""
    @AppStorage("draft.ingredient.carbs") private var draftCarbs = ""
    @AppStorage("draft.ingredient.fat") private var draftFat = ""
    @AppStorage("draft.ingredient.unit") private var draftUnit = "g"

    private var isEdit: Bool { editing != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Ingredient Info") {
                    TextField("Name", text: $name)
                    Picker("Default Unit", selection: $unit) {
                        ForEach(Ingredient.supportedUnits, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section {
                    macroField("Calories per 100\(unit)", text: $caloriesText)
                    macroField("Protein per 100\(unit) (g)", text: $proteinText)
                    macroField("Carbs per 100\(unit) (g)", text: $carbsText)
                    macroField("Fat per 100\(unit) (g)", text: $fatText)
                } header: {
                    Text("Macros")
                } footer: {
                    Text("Enter values per 100\(unit) — standard nutrition label format.")
                }

                // Live calc at 100g
                if let cal = Double(caloriesText), cal > 0 {
                    Section("Preview at 100\(unit)") {
                        NutritionSummaryRow(
                            calories: cal,
                            protein: Double(proteinText) ?? 0,
                            carbs: Double(carbsText) ?? 0,
                            fat: Double(fatText) ?? 0
                        )
                    }
                }
            }
            .navigationTitle(isEdit ? "Edit Ingredient" : "New Ingredient")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if !isEdit { clearDraft() }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .alert("Fix Before Saving", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
            .onAppear { loadExisting() }
            .onChange(of: name)         { if !isEdit { draftName = name } }
            .onChange(of: caloriesText) { if !isEdit { draftCalories = caloriesText } }
            .onChange(of: proteinText)  { if !isEdit { draftProtein = proteinText } }
            .onChange(of: carbsText)    { if !isEdit { draftCarbs = carbsText } }
            .onChange(of: fatText)      { if !isEdit { draftFat = fatText } }
            .onChange(of: unit)         { if !isEdit { draftUnit = unit } }
        }
    }

    private func macroField(_ label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label).font(.subheadline)
            Spacer()
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
        }
    }

    private func loadExisting() {
        guard let ing = editing else {
            // New ingredient — restore any in-progress draft
            name = draftName
            caloriesText = draftCalories
            proteinText = draftProtein
            carbsText = draftCarbs
            fatText = draftFat
            unit = draftUnit
            return
        }
        name = ing.name
        caloriesText = fmtD(ing.caloriesPer100g)
        proteinText = fmtD(ing.proteinPer100g)
        carbsText = fmtD(ing.carbsPer100g)
        fatText = fmtD(ing.fatPer100g)
        unit = ing.defaultUnit
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        guard let cal = Double(caloriesText), cal >= 0 else {
            alertMessage = "Enter a valid calorie value."
            showingAlert = true
            return
        }

        if let ing = editing {
            ing.name = trimmed
            ing.caloriesPer100g = cal
            ing.proteinPer100g = Double(proteinText) ?? 0
            ing.carbsPer100g = Double(carbsText) ?? 0
            ing.fatPer100g = Double(fatText) ?? 0
            ing.defaultUnit = unit
        } else {
            let ing = Ingredient(
                name: trimmed,
                caloriesPer100g: cal,
                proteinPer100g: Double(proteinText) ?? 0,
                carbsPer100g: Double(carbsText) ?? 0,
                fatPer100g: Double(fatText) ?? 0,
                defaultUnit: unit
            )
            modelContext.insert(ing)
            clearDraft()
        }
        dismiss()
    }

    private func clearDraft() {
        draftName = ""; draftCalories = ""; draftProtein = ""
        draftCarbs = ""; draftFat = ""; draftUnit = "g"
    }

    private func fmtD(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v)
    }
}

#Preview {
    NavigationStack { IngredientsLibraryView() }
        .modelContainer(for: [Ingredient.self, RecipeItem.self], inMemory: true)
}
