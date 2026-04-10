import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - CSV Import View

struct RecipeCSVImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var existingIngredients: [Ingredient]
    @Query private var existingRecipes: [Recipe]

    @State private var csvText = ""
    @State private var showingFilePicker = false
    @State private var importResult: ImportResult? = nil
    @State private var isProcessing = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $csvText)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 160)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Paste CSV")
                } footer: {
                    Text("Paste ingredient or recipe CSV data here, or import a file below. The first column must be \"type\": use \"ingredient\" or \"recipe_item\" to identify rows.")
                }

                Section {
                    Button {
                        showingFilePicker = true
                    } label: {
                        Label("Choose .csv File", systemImage: "doc.badge.plus")
                    }
                }

                if !csvText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section {
                        Button {
                            runImport()
                        } label: {
                            if isProcessing {
                                HStack {
                                    ProgressView().padding(.trailing, 4)
                                    Text("Importing…")
                                }
                            } else {
                                Label("Import", systemImage: "arrow.down.doc.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .disabled(isProcessing)
                        .listRowBackground(isProcessing ? Color.gray : Color.orange)
                    }
                }

                if let result = importResult {
                    Section("Import Summary") {
                        ResultRow(icon: "leaf.fill", color: .green,
                                  label: "Ingredients added", count: result.ingredientsAdded)
                        ResultRow(icon: "leaf", color: .secondary,
                                  label: "Ingredients skipped (duplicate)", count: result.ingredientsSkipped)
                        ResultRow(icon: "book.fill", color: .orange,
                                  label: "Recipes added", count: result.recipesAdded)
                        ResultRow(icon: "book", color: .secondary,
                                  label: "Recipes skipped (duplicate)", count: result.recipesSkipped)
                        if !result.errors.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Errors").font(.subheadline).foregroundStyle(.red)
                                ForEach(result.errors, id: \.self) { err in
                                    Text("• \(err)").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Import CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showingFilePicker,
                allowedContentTypes: [UTType.commaSeparatedText, UTType.plainText],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
        }
    }

    // MARK: - File import

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            // Security-scoped resource access
            guard url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                csvText = content
            }
        case .failure:
            break
        }
    }

    // MARK: - Import execution

    private func runImport() {
        isProcessing = true
        importResult = nil

        // Run on a background-ish dispatch but update UI on main
        DispatchQueue.main.async {
            let parser = RecipeCSVParser(
                csvText: csvText,
                existingIngredients: existingIngredients,
                existingRecipes: existingRecipes,
                modelContext: modelContext
            )
            importResult = parser.parse()
            isProcessing = false
        }
    }
}

// MARK: - Result row helper

private struct ResultRow: View {
    let icon: String
    let color: Color
    let label: String
    let count: Int

    var body: some View {
        HStack {
            Image(systemName: icon).foregroundStyle(color)
            Text(label).font(.subheadline)
            Spacer()
            Text("\(count)").font(.subheadline.bold())
        }
    }
}

// MARK: - Import result model

struct ImportResult {
    var ingredientsAdded = 0
    var ingredientsSkipped = 0
    var recipesAdded = 0
    var recipesSkipped = 0
    var errors: [String] = []
}

// MARK: - CSV Parser

/*
 CSV format — single file, mixed rows identified by "type" column.
 
 INGREDIENT rows:
   type, name, calories_per_100g, protein_per_100g, carbs_per_100g, fat_per_100g, default_unit
   ingredient, Moong Dal (cooked), 105, 7.0, 18.3, 0.4, g

 RECIPE_ITEM rows (must appear after the ingredient they reference):
   type, recipe_name, recipe_description, ingredient_name, amount, is_anchor, range_min_pct, range_max_pct
   recipe_item, Dal Tadka, Classic yellow dal, Moong Dal (cooked), 200, true, 50, 150
   recipe_item, Dal Tadka, , Ghee, 10, false, 50, 120
 
 Rules:
 - recipe_description is only read from the FIRST recipe_item row for a given recipe.
 - Rows with an unknown type are skipped with an error.
 - Ingredient names are matched case-insensitively.
 - Duplicate ingredient names → skipped.
 - Duplicate recipe names → skipped.
 - recipe_items referencing an unknown ingredient_name → error, row skipped.
*/

class RecipeCSVParser {
    let csvText: String
    let existingIngredients: [Ingredient]
    let existingRecipes: [Recipe]
    let modelContext: ModelContext

    init(csvText: String, existingIngredients: [Ingredient], existingRecipes: [Recipe], modelContext: ModelContext) {
        self.csvText = csvText
        self.existingIngredients = existingIngredients
        self.existingRecipes = existingRecipes
        self.modelContext = modelContext
    }

    func parse() -> ImportResult {
        var result = ImportResult()

        let lines = csvText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }

        guard !lines.isEmpty else { return result }

        // Check if first line is a header — detect by first field being "type"
        var dataLines = lines
        if let first = lines.first, parseFields(first).first?.lowercased() == "type" {
            dataLines = Array(lines.dropFirst())
        }

        // Working lookups (include newly added in this session)
        var ingredientLookup: [String: Ingredient] = Dictionary(
            existingIngredients.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var recipeNameSet: Set<String> = Set(existingRecipes.map { $0.name.lowercased() })

        // Recipes being built in this import pass (name -> Recipe)
        var newRecipes: [String: Recipe] = [:]

        for (idx, line) in dataLines.enumerated() {
            let fields = parseFields(line)
            guard let typeRaw = fields.first?.lowercased().trimmingCharacters(in: .whitespaces) else { continue }

            switch typeRaw {
            case "ingredient":
                parseIngredientRow(fields: fields, lookup: &ingredientLookup, result: &result, lineNum: idx + 2)

            case "recipe_item":
                parseRecipeItemRow(
                    fields: fields,
                    ingredientLookup: ingredientLookup,
                    recipeNameSet: &recipeNameSet,
                    newRecipes: &newRecipes,
                    result: &result,
                    lineNum: idx + 2
                )

            default:
                result.errors.append("Line \(idx + 2): Unknown type '\(typeRaw)'")
            }
        }

        // Insert completed new recipes
        for recipe in newRecipes.values {
            modelContext.insert(recipe)
            result.recipesAdded += 1
        }

        return result
    }

    // MARK: - Row parsers

    private func parseIngredientRow(fields: [String], lookup: inout [String: Ingredient], result: inout ImportResult, lineNum: Int) {
        // fields: type, name, calories_per_100g, protein, carbs, fat, [unit]
        guard fields.count >= 6 else {
            result.errors.append("Line \(lineNum): Ingredient row needs at least 6 columns.")
            return
        }
        let name = fields[1].trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            result.errors.append("Line \(lineNum): Ingredient name is empty.")
            return
        }
        let key = name.lowercased()
        if lookup[key] != nil {
            result.ingredientsSkipped += 1
            return
        }
        guard let cal = Double(fields[2].trimmingCharacters(in: .whitespaces)) else {
            result.errors.append("Line \(lineNum): Invalid calories for '\(name)'.")
            return
        }
        let protein = Double(fields[3].trimmingCharacters(in: .whitespaces)) ?? 0
        let carbs   = Double(fields[4].trimmingCharacters(in: .whitespaces)) ?? 0
        let fat     = Double(fields[5].trimmingCharacters(in: .whitespaces)) ?? 0
        let unit    = fields.count > 6 ? fields[6].trimmingCharacters(in: .whitespaces) : "g"

        let ing = Ingredient(
            name: name,
            caloriesPer100g: cal,
            proteinPer100g: protein,
            carbsPer100g: carbs,
            fatPer100g: fat,
            defaultUnit: unit.isEmpty ? "g" : unit
        )
        modelContext.insert(ing)
        lookup[key] = ing
        result.ingredientsAdded += 1
    }

    private func parseRecipeItemRow(
        fields: [String],
        ingredientLookup: [String: Ingredient],
        recipeNameSet: inout Set<String>,
        newRecipes: inout [String: Recipe],
        result: inout ImportResult,
        lineNum: Int
    ) {
        // fields: type, recipe_name, recipe_description, ingredient_name, amount, is_anchor, [range_min_pct], [range_max_pct]
        guard fields.count >= 5 else {
            result.errors.append("Line \(lineNum): recipe_item row needs at least 5 columns.")
            return
        }
        let recipeName = fields[1].trimmingCharacters(in: .whitespaces)
        let recipeDesc = fields.count > 2 ? fields[2].trimmingCharacters(in: .whitespaces) : ""
        let ingName    = fields[3].trimmingCharacters(in: .whitespaces)
        let amountStr  = fields[4].trimmingCharacters(in: .whitespaces)

        guard !recipeName.isEmpty else {
            result.errors.append("Line \(lineNum): recipe_name is empty.")
            return
        }

        let recipeKey = recipeName.lowercased()

        // Skip if recipe already exists in the store
        if recipeNameSet.contains(recipeKey) && newRecipes[recipeKey] == nil {
            result.recipesSkipped += 1
            return
        }

        guard let ingredient = ingredientLookup[ingName.lowercased()] else {
            result.errors.append("Line \(lineNum): Ingredient '\(ingName)' not found. Import it first.")
            return
        }

        guard let amount = Double(amountStr), amount > 0 else {
            result.errors.append("Line \(lineNum): Invalid amount '\(amountStr)' for '\(ingName)'.")
            return
        }

        let isAnchor    = fields.count > 5 ? (fields[5].trimmingCharacters(in: .whitespaces).lowercased() == "true") : false
        let minPct      = fields.count > 6 ? (Double(fields[6].trimmingCharacters(in: .whitespaces)) ?? 50) : 50.0
        let maxPct      = fields.count > 7 ? (Double(fields[7].trimmingCharacters(in: .whitespaces)) ?? 150) : 150.0

        // Get or create the recipe
        if newRecipes[recipeKey] == nil {
            if recipeNameSet.contains(recipeKey) {
                // already reported skip above
                return
            }
            let recipe = Recipe(name: recipeName, recipeDescription: recipeDesc)
            newRecipes[recipeKey] = recipe
            recipeNameSet.insert(recipeKey)
        }

        let recipe = newRecipes[recipeKey]!
        let item = RecipeItem(
            ingredient: ingredient,
            amount: amount,
            isAnchor: isAnchor,
            sortOrder: recipe.items.count,
            rangeMinPct: minPct,
            rangeMaxPct: maxPct
        )
        item.recipe = recipe
        recipe.items.append(item)
    }

    // MARK: - CSV field parser (handles quoted fields)

    private func parseFields(_ line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false

        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                fields.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        fields.append(current)
        return fields
    }
}

#Preview {
    RecipeCSVImportView()
        .modelContainer(for: [Ingredient.self, Recipe.self, RecipeItem.self], inMemory: true)
}
