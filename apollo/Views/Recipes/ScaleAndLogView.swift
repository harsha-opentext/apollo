import SwiftUI
import SwiftData

struct ScaleAndLogView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var recipe: Recipe

    // Top-level tab
    @State private var topTab: TopTab = .scale

    private enum TopTab { case scale, optimizer }

    // Scale & Log mode
    @State private var inputMode: InputMode = .targetCalories
    @State private var targetCaloriesText: String = ""
    @State private var multiplierText: String = "1.0"
    @State private var healthScore: Int = 0  // 0 = not set

    private enum InputMode: String, CaseIterable {
        case targetCalories = "Target Calories"
        case multiplier = "Multiplier"
    }

    private var scaleFactor: Double {
        switch inputMode {
        case .targetCalories:
            let target = Double(targetCaloriesText) ?? 0
            return recipe.scaleFactor(for: target)
        case .multiplier:
            return Double(multiplierText) ?? 1.0
        }
    }

    private var scaledCalories: Double  { recipe.totalCalories * scaleFactor }
    private var scaledProtein: Double   { recipe.totalProtein * scaleFactor }
    private var scaledCarbs: Double     { recipe.totalCarbs * scaleFactor }
    private var scaledFat: Double       { recipe.totalFat * scaleFactor }

    private var canLog: Bool {
        scaleFactor > 0 && scaledCalories > 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Top-level tab: Scale & Log  |  Optimizer
                Picker("", selection: $topTab) {
                    Text("Scale & Log").tag(TopTab.scale)
                    Text("Optimizer").tag(TopTab.optimizer)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 10)
                .padding(.bottom, 6)

                if topTab == .scale {
                    scaleContent
                } else {
                    RecipeOptimizerView(recipe: recipe)
                }
            }
            .navigationTitle("Use Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    // MARK: - Scale & Log content

    @ViewBuilder
    private var scaleContent: some View {
        List {
            // Input mode picker
            Section {
                Picker("Mode", selection: $inputMode) {
                    ForEach(InputMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .padding(.horizontal)
            }

            // Input field
            Section {
                if inputMode == .targetCalories {
                    HStack {
                        Text("Target Calories")
                        Spacer()
                        TextField("e.g. 500", text: $targetCaloriesText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                        Text("kcal")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    HStack {
                        Text("Multiplier")
                        Spacer()
                        TextField("e.g. 1.5", text: $multiplierText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("×")
                            .foregroundStyle(.secondary)
                    }
                }
            }

                // Scaled nutrition summary
                Section("Scaled Nutrition") {
                    NutritionSummaryRow(
                        calories: scaledCalories,
                        protein: scaledProtein,
                        carbs: scaledCarbs,
                        fat: scaledFat
                    )
                }

                // Scaled ingredients
                Section("Scaled Ingredients") {
                    ForEach(recipe.sortedItems) { item in
                        HStack {
                            Text(item.displayName)
                                .font(.subheadline)
                            if item.isAnchor {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                            Spacer()
                            Text("\(formatAmount(item.scaledAmount(factor: scaleFactor))) \(item.unit)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // Health score (optional)
                Section("Health Score (optional)") {
                    HStack {
                        Text("Score")
                        Spacer()
                        Picker("Health Score", selection: $healthScore) {
                            Text("None").tag(0)
                            ForEach(1...10, id: \.self) { score in
                                Text("\(score)/10").tag(score)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
            .safeAreaInset(edge: .bottom) {
                Button {
                    logEntry()
                } label: {
                    Text("Add to Today — \(Int(scaledCalories)) kcal")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(canLog ? Color.orange : Color.gray)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }
                .disabled(!canLog)
            }
            .onAppear {
                if recipe.totalCalories > 0 {
                    targetCaloriesText = String(Int(recipe.totalCalories))
                }
            }
        } // end List / scaleContent
    }

    // MARK: - Log entry

    private func logEntry() {
        let entry = CalorieEntry(
            food: recipe.name,
            calories: scaledCalories.rounded(),
            protein: scaledProtein,
            carbs: scaledCarbs,
            fat: scaledFat,
            healthScore: healthScore == 0 ? nil : healthScore,
            time: DateHelpers.timeString(from: Date()),
            date: DateHelpers.startOfDay()
        )
        modelContext.insert(entry)
        recipe.lastUsedDate = Date()
        dismiss()
    }

    private func formatAmount(_ amount: Double) -> String {
        amount < 10
            ? String(format: "%.1f", amount)
            : String(format: "%.0f", amount)
    }
}

#Preview {
    let recipe = Recipe(name: "Palak Paneer")
    return ScaleAndLogView(recipe: recipe)
        .modelContainer(for: [Recipe.self, RecipeItem.self, Ingredient.self, CalorieEntry.self], inMemory: true)
}
