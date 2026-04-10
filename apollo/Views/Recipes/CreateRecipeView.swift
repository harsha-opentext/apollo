import SwiftUI
import SwiftData

// MARK: - Create / Edit Recipe View

struct CreateRecipeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Ingredient.name) private var allIngredients: [Ingredient]

    var editingRecipe: Recipe? = nil

    @State private var name = ""
    @State private var recipeDescription = ""
    @State private var itemDrafts: [ItemDraft] = []
    @State private var showingIngredientPicker = false
    @State private var showingValidationAlert = false
    @State private var validationMessage = ""

    // Persisted draft — only used when creating a new recipe (not editing)
    @AppStorage("draft.recipe.name") private var draftName = ""
    @AppStorage("draft.recipe.desc") private var draftDesc = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Recipe Info") {
                    TextField("Name", text: $name)
                    TextField("Description (optional)", text: $recipeDescription, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section {
                    ForEach($itemDrafts) { $draft in
                        ItemDraftRow(
                            draft: $draft,
                            onDelete: { itemDrafts.removeAll { $0.id == draft.id } },
                            onSetAnchor: {
                                for i in itemDrafts.indices {
                                    itemDrafts[i].isAnchor = (itemDrafts[i].id == draft.id)
                                }
                            }
                        )
                    }
                    .onMove { from, to in itemDrafts.move(fromOffsets: from, toOffset: to) }

                    Button {
                        showingIngredientPicker = true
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
                } footer: {
                    Text("Tap ★ on an ingredient to mark it as the anchor — the primary item that drives scaling. Drag to reorder.")
                }

                if !itemDrafts.isEmpty {
                    Section("Nutrition at Base Serving") {
                        NutritionSummaryRow(
                            calories: previewCalories,
                            protein: previewProtein,
                            carbs: previewCarbs,
                            fat: previewFat
                        )
                    }
                }
            }
            .navigationTitle(editingRecipe == nil ? "New Recipe" : "Edit Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if editingRecipe == nil { draftName = ""; draftDesc = "" }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    EditButton()
                    Spacer()
                }
            }
            .alert("Fix Before Saving", isPresented: $showingValidationAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(validationMessage)
            }
            .sheet(isPresented: $showingIngredientPicker) {
                IngredientPickerSheet(
                    alreadyAdded: Set(itemDrafts.compactMap { $0.ingredientID }),
                    onSelect: { ingredient in
                        itemDrafts.append(ItemDraft(ingredient: ingredient, sortOrder: itemDrafts.count))
                    }
                )
            }
            .onAppear { loadExisting() }
            .onChange(of: name) {
                if editingRecipe == nil { draftName = name }
            }
            .onChange(of: recipeDescription) {
                if editingRecipe == nil { draftDesc = recipeDescription }
            }
        }
    }

    // MARK: - Totals

    private var previewCalories: Double { itemDrafts.reduce(0) { $0 + $1.caloriesAtBase } }
    private var previewProtein: Double  { itemDrafts.reduce(0) { $0 + $1.proteinAtBase } }
    private var previewCarbs: Double    { itemDrafts.reduce(0) { $0 + $1.carbsAtBase } }
    private var previewFat: Double      { itemDrafts.reduce(0) { $0 + $1.fatAtBase } }

    // MARK: - Load for editing

    private func loadExisting() {
        guard let recipe = editingRecipe else {
            // New recipe — restore any in-progress draft
            name = draftName
            recipeDescription = draftDesc
            return
        }
        name = recipe.name
        recipeDescription = recipe.recipeDescription
        itemDrafts = recipe.sortedItems.enumerated().map { idx, item in
            ItemDraft(from: item, sortOrder: idx)
        }
    }

    // MARK: - Save

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        if !itemDrafts.isEmpty {
            let anchorCount = itemDrafts.filter { $0.isAnchor }.count
            if anchorCount == 0 {
                validationMessage = "Mark one ingredient as the anchor (★) before saving."
                showingValidationAlert = true
                return
            }
            if anchorCount > 1 {
                validationMessage = "Only one ingredient can be the anchor (★)."
                showingValidationAlert = true
                return
            }
            for draft in itemDrafts {
                if draft.amount <= 0 {
                    validationMessage = "All ingredients must have an amount greater than 0."
                    showingValidationAlert = true
                    return
                }
                if draft.rangeMinPct >= draft.rangeMaxPct {
                    validationMessage = "Range min must be less than range max for '\(draft.displayName)'."
                    showingValidationAlert = true
                    return
                }
            }
        }

        if let recipe = editingRecipe {
            recipe.name = trimmed
            recipe.recipeDescription = recipeDescription
            for item in recipe.items { modelContext.delete(item) }
            recipe.items = []
            insertItems(into: recipe)
        } else {
            let recipe = Recipe(name: trimmed, recipeDescription: recipeDescription)
            modelContext.insert(recipe)
            insertItems(into: recipe)
            // Clear the persisted new-recipe draft
            draftName = ""
            draftDesc = ""
        }

        dismiss()
    }

    private func insertItems(into recipe: Recipe) {
        for (idx, draft) in itemDrafts.enumerated() {
            guard let ingredient = draft.resolvedIngredient(in: allIngredients) else { continue }
            let item = RecipeItem(
                ingredient: ingredient,
                amount: draft.amount,
                isAnchor: draft.isAnchor,
                sortOrder: idx,
                rangeMinPct: draft.rangeMinPct,
                rangeMaxPct: draft.rangeMaxPct
            )
            item.recipe = recipe
            modelContext.insert(item)
            recipe.items.append(item)
        }
    }
}

// MARK: - Item Draft

struct ItemDraft: Identifiable {
    let id: UUID
    var ingredientID: UUID?
    var ingredientName: String
    var amountText: String
    var unit: String
    var isAnchor: Bool
    var rangeMinPctText: String
    var rangeMaxPctText: String
    var sortOrder: Int

    // Cached macros for preview (from Ingredient at init time)
    var caloriesPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double

    var amount: Double       { Double(amountText) ?? 0 }
    var rangeMinPct: Double  { Double(rangeMinPctText) ?? 50 }
    var rangeMaxPct: Double  { Double(rangeMaxPctText) ?? 150 }
    var displayName: String  { ingredientName }

    var caloriesAtBase: Double { (amount / 100.0) * caloriesPer100g }
    var proteinAtBase: Double  { (amount / 100.0) * proteinPer100g }
    var carbsAtBase: Double    { (amount / 100.0) * carbsPer100g }
    var fatAtBase: Double      { (amount / 100.0) * fatPer100g }

    init(ingredient: Ingredient, sortOrder: Int) {
        self.id = UUID()
        self.ingredientID = ingredient.id
        self.ingredientName = ingredient.name
        self.amountText = ""
        self.unit = ingredient.defaultUnit
        self.isAnchor = false
        self.rangeMinPctText = "50"
        self.rangeMaxPctText = "150"
        self.sortOrder = sortOrder
        self.caloriesPer100g = ingredient.caloriesPer100g
        self.proteinPer100g = ingredient.proteinPer100g
        self.carbsPer100g = ingredient.carbsPer100g
        self.fatPer100g = ingredient.fatPer100g
    }

    init(from item: RecipeItem, sortOrder: Int) {
        self.id = UUID()
        self.ingredientID = item.ingredient?.id
        self.ingredientName = item.displayName
        self.amountText = fmtDbl(item.amount)
        self.unit = item.unit
        self.isAnchor = item.isAnchor
        self.rangeMinPctText = fmtDbl(item.rangeMinPct)
        self.rangeMaxPctText = fmtDbl(item.rangeMaxPct)
        self.sortOrder = sortOrder
        self.caloriesPer100g = item.ingredient?.caloriesPer100g ?? 0
        self.proteinPer100g  = item.ingredient?.proteinPer100g ?? 0
        self.carbsPer100g    = item.ingredient?.carbsPer100g ?? 0
        self.fatPer100g      = item.ingredient?.fatPer100g ?? 0
    }

    func resolvedIngredient(in ingredients: [Ingredient]) -> Ingredient? {
        guard let id = ingredientID else { return nil }
        return ingredients.first { $0.id == id }
    }
}

private func fmtDbl(_ v: Double) -> String {
    v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v)
}

// MARK: - Item Draft Row

private struct ItemDraftRow: View {
    @Binding var draft: ItemDraft
    let onDelete: () -> Void
    let onSetAnchor: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header
            HStack {
                Text(draft.displayName).font(.headline)
                Spacer()
                Button { onSetAnchor() } label: {
                    Image(systemName: draft.isAnchor ? "star.fill" : "star")
                        .foregroundStyle(draft.isAnchor ? .orange : .secondary)
                }
                .buttonStyle(.borderless)
                Button(role: .destructive) { onDelete() } label: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
            }

            // Amount
            HStack {
                TextField("Amount", text: $draft.amountText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 100)
                Text(draft.unit)
                    .foregroundStyle(.secondary)
                Spacer()
                // Live kcal preview
                if draft.caloriesAtBase > 0 {
                    Text("\(Int(draft.caloriesAtBase)) kcal")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
            }

            // Range
            HStack(spacing: 4) {
                Image(systemName: "slider.horizontal.3")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                TextField("Min%", text: $draft.rangeMinPctText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
                Text("–").foregroundStyle(.secondary)
                TextField("Max%", text: $draft.rangeMaxPctText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
                Text("% scale range")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            // Macro preview
            if draft.amount > 0 {
                HStack(spacing: 8) {
                    Text("P \(String(format: "%.1f", draft.proteinAtBase))g").foregroundStyle(.blue)
                    Text("C \(String(format: "%.1f", draft.carbsAtBase))g").foregroundStyle(.orange)
                    Text("F \(String(format: "%.1f", draft.fatAtBase))g").foregroundStyle(.pink)
                }
                .font(.caption2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Ingredient Picker Sheet

struct IngredientPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Ingredient.name) private var ingredients: [Ingredient]

    let alreadyAdded: Set<UUID>
    let onSelect: (Ingredient) -> Void

    @State private var search = ""

    private var filtered: [Ingredient] {
        let base = search.isEmpty ? ingredients : ingredients.filter {
            $0.name.localizedCaseInsensitiveContains(search)
        }
        return base.filter { !alreadyAdded.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { ingredient in
                Button {
                    onSelect(ingredient)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ingredient.name).font(.headline).foregroundStyle(.primary)
                            Text("\(Int(ingredient.caloriesPer100g)) kcal · P\(String(format: "%.0f", ingredient.proteinPer100g)) C\(String(format: "%.0f", ingredient.carbsPer100g)) F\(String(format: "%.0f", ingredient.fatPer100g)) per 100\(ingredient.defaultUnit)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "plus.circle").foregroundStyle(.orange)
                    }
                }
            }
            .searchable(text: $search, prompt: "Search ingredients")
            .navigationTitle("Pick Ingredient")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView(search.isEmpty ? "All ingredients already added" : "No results", systemImage: "magnifyingglass")
                }
            }
        }
    }
}

#Preview {
    CreateRecipeView()
        .modelContainer(for: [Recipe.self, RecipeItem.self, Ingredient.self], inMemory: true)
}
