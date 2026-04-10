import SwiftUI
import SwiftData

// MARK: - Draft structs (value types to avoid editing SwiftData in-place before save)

struct PlayableIngredientDraft: Identifiable {
    var id = UUID()
    var ingredientID: UUID
    var name: String
    var amountText: String = ""
    var unit: String
    var caloriesPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double

    var amount: Double   { Double(amountText) ?? 0 }
    var calories: Double { (amount / 100.0) * caloriesPer100g }
    var protein: Double  { (amount / 100.0) * proteinPer100g }
    var carbs: Double    { (amount / 100.0) * carbsPer100g }
    var fat: Double      { (amount / 100.0) * fatPer100g }

    init(ingredient: Ingredient, prefilledAmount: Double = 0) {
        self.ingredientID    = ingredient.id
        self.name            = ingredient.name
        self.amountText      = prefilledAmount > 0 ? fmtPlayableDbl(prefilledAmount) : ""
        self.unit            = ingredient.defaultUnit
        self.caloriesPer100g = ingredient.caloriesPer100g
        self.proteinPer100g  = ingredient.proteinPer100g
        self.carbsPer100g    = ingredient.carbsPer100g
        self.fatPer100g      = ingredient.fatPer100g
    }

    // Restore from a saved PlayableRecipeIngredient when editing
    init(from saved: PlayableRecipeIngredient) {
        self.id              = saved.id
        self.ingredientID    = saved.ingredientID ?? UUID()
        self.name            = saved.name
        self.amountText      = fmtPlayableDbl(saved.amount)
        self.unit            = saved.unit
        self.caloriesPer100g = saved.caloriesPer100g
        self.proteinPer100g  = saved.proteinPer100g
        self.carbsPer100g    = saved.carbsPer100g
        self.fatPer100g      = saved.fatPer100g
    }
}

struct StepDraft: Identifiable {
    var id = UUID()
    var title: String = ""
    var description: String = ""
    var hasTimer: Bool = false
    var timerMinutes: Int = 0
    var timerSeconds: Int = 0

    var totalTimerSeconds: Int { timerMinutes * 60 + timerSeconds }
}

private func fmtPlayableDbl(_ v: Double) -> String {
    v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v)
}

// MARK: - Main View

struct CreatePlayableRecipeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var editingRecipe: PlayableRecipe? = nil

    @State private var name: String = ""
    @State private var recipeDescription: String = ""
    @State private var ingredients: [PlayableIngredientDraft] = []
    @State private var steps: [StepDraft] = []

    @State private var showImportPicker = false
    @State private var showIngredientPicker = false

    @Query(sort: \Ingredient.name) private var allIngredients: [Ingredient]

    private var isEditing: Bool { editingRecipe != nil }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var addedIngredientIDs: Set<UUID> {
        Set(ingredients.map { $0.ingredientID })
    }

    private var previewCalories: Double { ingredients.reduce(0) { $0 + $1.calories } }
    private var previewProtein: Double  { ingredients.reduce(0) { $0 + $1.protein } }
    private var previewCarbs: Double    { ingredients.reduce(0) { $0 + $1.carbs } }
    private var previewFat: Double      { ingredients.reduce(0) { $0 + $1.fat } }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Basic Info
                Section("Recipe Info") {
                    TextField("Name", text: $name)
                    TextField("Description (optional)", text: $recipeDescription, axis: .vertical)
                        .lineLimit(2...4)
                }

                // MARK: Import from existing recipe
                if !isEditing {
                    Section {
                        Button {
                            showImportPicker = true
                        } label: {
                            Label("Import from Existing Recipe", systemImage: "arrow.down.doc")
                        }
                    } footer: {
                        Text("Copies name and ingredients from an existing recipe as a starting point.")
                    }
                }

                // MARK: Ingredients
                Section {
                    ForEach($ingredients) { $ingredient in
                        PlayableIngredientRow(draft: $ingredient) {
                            ingredients.removeAll { $0.id == ingredient.id }
                        }
                    }
                    .onMove { from, to in ingredients.move(fromOffsets: from, toOffset: to) }
                    .onDelete { offsets in ingredients.remove(atOffsets: offsets) }

                    Button {
                        showIngredientPicker = true
                    } label: {
                        Label("Add Ingredient from Library", systemImage: "plus")
                    }
                    .disabled(allIngredients.isEmpty)

                    if allIngredients.isEmpty {
                        Text("Add ingredients to your library first (Ingredients tab).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Ingredients")
                }

                // MARK: Nutrition preview
                if !ingredients.isEmpty {
                    Section("Nutrition at Base Serving") {
                        HStack {
                            MacroPreviewChip(label: "Calories", value: previewCalories, unit: "kcal", color: .orange)
                            MacroPreviewChip(label: "Protein",  value: previewProtein,  unit: "g",    color: .blue)
                            MacroPreviewChip(label: "Carbs",    value: previewCarbs,    unit: "g",    color: .green)
                            MacroPreviewChip(label: "Fat",      value: previewFat,      unit: "g",    color: .yellow)
                        }
                        .padding(.vertical, 4)
                    }
                }

                // MARK: Steps
                Section {
                    ForEach($steps) { $step in
                        StepDraftRow(draft: $step)
                    }
                    .onMove { from, to in steps.move(fromOffsets: from, toOffset: to) }
                    .onDelete { offsets in steps.remove(atOffsets: offsets) }

                    Button {
                        steps.append(StepDraft())
                    } label: {
                        Label("Add Step", systemImage: "plus")
                    }
                } header: {
                    Text("Steps")
                }
            }
            .navigationTitle(isEditing ? "Edit Recipe" : "New Playable Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                        .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    EditButton()
                    Spacer()
                }
            }
            .sheet(isPresented: $showImportPicker) {
                RecipeImportPickerView { recipe in
                    importFromRecipe(recipe)
                }
            }
            .sheet(isPresented: $showIngredientPicker) {
                IngredientPickerSheet(
                    alreadyAdded: addedIngredientIDs,
                    onSelect: { ingredient in
                        ingredients.append(PlayableIngredientDraft(ingredient: ingredient))
                    }
                )
            }
            .onAppear {
                populateFromEditing()
            }
        }
    }

    // MARK: - Helpers

    private func importFromRecipe(_ recipe: Recipe) {
        if name.isEmpty { name = recipe.name }
        if recipeDescription.isEmpty { recipeDescription = recipe.recipeDescription }

        for item in recipe.sortedItems {
            guard let ing = item.ingredient else { continue }
            // Skip if already added
            guard !addedIngredientIDs.contains(ing.id) else { continue }
            ingredients.append(PlayableIngredientDraft(ingredient: ing, prefilledAmount: item.amount))
        }
    }

    private func populateFromEditing() {
        guard let r = editingRecipe else { return }
        name = r.name
        recipeDescription = r.recipeDescription
        ingredients = r.sortedIngredients.map { PlayableIngredientDraft(from: $0) }
        steps = r.sortedSteps.map { step in
            StepDraft(
                id: step.id,
                title: step.title,
                description: step.stepDescription,
                hasTimer: step.hasTimer,
                timerMinutes: step.timerSeconds / 60,
                timerSeconds: step.timerSeconds % 60
            )
        }
    }

    private func save() {
        if let existing = editingRecipe {
            existing.name = name.trimmingCharacters(in: .whitespaces)
            existing.recipeDescription = recipeDescription
            for ing in existing.ingredients { modelContext.delete(ing) }
            for step in existing.steps { modelContext.delete(step) }
            insertChildren(into: existing)
        } else {
            let recipe = PlayableRecipe(
                name: name.trimmingCharacters(in: .whitespaces),
                recipeDescription: recipeDescription
            )
            modelContext.insert(recipe)
            insertChildren(into: recipe)
        }
        dismiss()
    }

    private func insertChildren(into recipe: PlayableRecipe) {
        for (idx, draft) in ingredients.enumerated() {
            guard draft.amount > 0 else { continue }
            let ing = PlayableRecipeIngredient(
                ingredientID: draft.ingredientID,
                name: draft.name,
                amount: draft.amount,
                unit: draft.unit,
                caloriesPer100g: draft.caloriesPer100g,
                proteinPer100g: draft.proteinPer100g,
                carbsPer100g: draft.carbsPer100g,
                fatPer100g: draft.fatPer100g,
                sortOrder: idx
            )
            ing.recipe = recipe
            modelContext.insert(ing)
        }

        for (idx, draft) in steps.enumerated() {
            guard !draft.title.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            let step = PlayableStep(
                title: draft.title.trimmingCharacters(in: .whitespaces),
                stepDescription: draft.description,
                timerSeconds: draft.hasTimer ? draft.totalTimerSeconds : 0,
                sortOrder: idx
            )
            step.recipe = recipe
            modelContext.insert(step)
        }
    }
}

// MARK: - Ingredient row

private struct PlayableIngredientRow: View {
    @Binding var draft: PlayableIngredientDraft
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(draft.name).font(.headline)
                Spacer()
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
            }

            HStack {
                TextField("Amount", text: $draft.amountText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 100)
                Text(draft.unit).foregroundStyle(.secondary)
                Spacer()
                if draft.calories > 0 {
                    Text("\(Int(draft.calories)) kcal")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
            }

            if draft.amount > 0 {
                HStack(spacing: 8) {
                    Text("P \(String(format: "%.1f", draft.protein))g").foregroundStyle(.blue)
                    Text("C \(String(format: "%.1f", draft.carbs))g").foregroundStyle(.orange)
                    Text("F \(String(format: "%.1f", draft.fat))g").foregroundStyle(.pink)
                }
                .font(.caption2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Step draft row

private struct StepDraftRow: View {
    @Binding var draft: StepDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Step title", text: $draft.title)
                .font(.headline)

            TextField("Description (optional)", text: $draft.description, axis: .vertical)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1...3)

            Toggle("Timer", isOn: $draft.hasTimer)
                .font(.subheadline)

            if draft.hasTimer {
                HStack(spacing: 4) {
                    Picker("Minutes", selection: $draft.timerMinutes) {
                        ForEach(0..<60) { m in Text("\(m) min").tag(m) }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 110, height: 80)
                    .clipped()

                    Picker("Seconds", selection: $draft.timerSeconds) {
                        ForEach([0, 5, 10, 15, 20, 30, 45], id: \.self) { s in
                            Text("\(s) sec").tag(s)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 110, height: 80)
                    .clipped()
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Nutrition preview chip

private struct MacroPreviewChip: View {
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

// MARK: - Import picker (from existing Recipe library)

private struct RecipeImportPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    let onSelect: (Recipe) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    ContentUnavailableView(
                        "No Recipes",
                        systemImage: "book.closed",
                        description: Text("Create a recipe in the Recipes tab first.")
                    )
                } else {
                    List(recipes) { recipe in
                        Button {
                            onSelect(recipe)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(recipe.name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("\(recipe.items.count) ingredients · \(Int(recipe.totalCalories)) kcal")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Import from Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    CreatePlayableRecipeView()
        .modelContainer(
            for: [PlayableRecipe.self, PlayableStep.self, PlayableRecipeIngredient.self, Recipe.self, RecipeItem.self, Ingredient.self],
            inMemory: true
        )
}

