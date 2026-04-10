import SwiftUI
import SwiftData

// MARK: - Optimizer UI

struct RecipeOptimizerView: View {
    let recipe: Recipe

    @State private var targetCaloriesText = ""
    @State private var calorieTolText     = "30"

    @State private var useMinProtein = false;  @State private var minProteinText = ""
    @State private var useMaxProtein = false;  @State private var maxProteinText = ""
    @State private var useMinFat     = false;  @State private var minFatText     = ""
    @State private var useMaxFat     = false;  @State private var maxFatText     = ""
    @State private var useMinCarbs   = false;  @State private var minCarbsText   = ""
    @State private var useMaxCarbs   = false;  @State private var maxCarbsText   = ""

    @State private var result: OptimizerResult? = nil
    @State private var isRunning = false

    @Environment(\.modelContext) private var modelContext
    @State private var healthScore = 0
    @State private var showingLogConfirm = false

    private var baseCalories: Double { recipe.totalCalories }
    private var canRun: Bool { Double(targetCaloriesText) != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                // About card
                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Scales each ingredient within its allowed range to hit your calorie target while **maximising protein**.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Base: \(Int(baseCalories)) kcal · P\(fmt1(recipe.totalProtein))g · C\(fmt1(recipe.totalCarbs))g · F\(fmt1(recipe.totalFat))g")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal)

                // Target calories
                GroupBox("Target Calories") {
                    VStack(spacing: 10) {
                        HStack {
                            Text("Target")
                            Spacer()
                            TextField("e.g. 500", text: $targetCaloriesText)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text("kcal").foregroundStyle(.secondary)
                        }
                        HStack {
                            Text("Tolerance ±")
                                .foregroundStyle(.secondary)
                                .font(.subheadline)
                            Spacer()
                            TextField("30", text: $calorieTolText)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 60)
                            Text("kcal")
                                .foregroundStyle(.secondary)
                                .font(.subheadline)
                        }
                    }
                }
                .padding(.horizontal)

                // Macro constraints
                GroupBox("Macro Constraints (optional)") {
                    VStack(spacing: 0) {
                        MacroConstraintRow(label: "Protein", unit: "g",
                                           useMin: $useMinProtein, minText: $minProteinText,
                                           useMax: $useMaxProtein, maxText: $maxProteinText)
                        Divider()
                        MacroConstraintRow(label: "Fat", unit: "g",
                                           useMin: $useMinFat,     minText: $minFatText,
                                           useMax: $useMaxFat,     maxText: $maxFatText)
                        Divider()
                        MacroConstraintRow(label: "Carbs", unit: "g",
                                           useMin: $useMinCarbs,   minText: $minCarbsText,
                                           useMax: $useMaxCarbs,   maxText: $maxCarbsText)
                    }
                }
                .padding(.horizontal)

                // Ingredient ranges disclosure
                GroupBox {
                    DisclosureGroup("Ingredient ranges used by optimizer") {
                        VStack(spacing: 6) {
                            ForEach(recipe.sortedItems) { item in
                                HStack(spacing: 6) {
                                    if item.isAnchor {
                                        Image(systemName: "star.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                    Text(item.displayName)
                                        .font(.subheadline)
                                    Spacer()
                                    Text("\(Int(item.rangeMinPct))%–\(Int(item.rangeMaxPct))%")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("(\(fmt0(item.amount * item.rangeMinPct/100))–\(fmt0(item.amount * item.rangeMaxPct/100)) \(item.unit))")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal)

                // Run button
                Button {
                    runOptimizer()
                } label: {
                    HStack {
                        Spacer()
                        if isRunning {
                            ProgressView().tint(.white)
                        } else {
                            Label("Run Optimizer", systemImage: "function")
                                .font(.headline)
                        }
                        Spacer()
                    }
                    .padding()
                    .background(canRun ? Color.purple : Color.gray)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!canRun || isRunning)
                .padding(.horizontal)

                // Result area
                if let r = result {
                    if r.success {
                        OptimizerResultView(
                            result: r,
                            recipeName: recipe.name,
                            healthScore: $healthScore,
                            onLog: { showingLogConfirm = true }
                        )
                        .padding(.horizontal)
                    } else {
                        GroupBox {
                            Label(r.failureReason ?? "Unknown error",
                                  systemImage: "exclamationmark.triangle")
                                .foregroundStyle(.orange)
                                .font(.subheadline)
                        }
                        .padding(.horizontal)
                    }
                }

                Spacer(minLength: 40)
            }
            .padding(.top)
        }
        .confirmationDialog("Add to Today",
                            isPresented: $showingLogConfirm,
                            titleVisibility: .visible) {
            if let r = result {
                Button("Add — \(Int(r.totalCalories)) kcal") { logResult() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let r = result {
                Text("P \(fmt1(r.totalProtein))g · C \(fmt1(r.totalCarbs))g · F \(fmt1(r.totalFat))g")
            }
        }
    }

    // MARK: - Run

    private func runOptimizer() {
        guard let targetCal = Double(targetCaloriesText) else { return }
        isRunning = true
        result = nil

        let proxies = recipe.sortedItems.map { RecipeItemProxy(from: $0) }
        let query = OptimizerQuery(
            targetCalories: targetCal,
            calorieTolerance: Double(calorieTolText) ?? 30,
            minProtein: useMinProtein ? Double(minProteinText) : nil,
            maxProtein: useMaxProtein ? Double(maxProteinText) : nil,
            minFat:     useMinFat     ? Double(minFatText)     : nil,
            maxFat:     useMaxFat     ? Double(maxFatText)     : nil,
            minCarbs:   useMinCarbs   ? Double(minCarbsText)   : nil,
            maxCarbs:   useMaxCarbs   ? Double(maxCarbsText)   : nil
        )

        Task.detached(priority: .userInitiated) {
            let r = RecipeOptimizer.optimize(items: proxies, query: query)
            await MainActor.run {
                result = r
                isRunning = false
            }
        }
    }

    // MARK: - Log

    private func logResult() {
        guard let r = result, r.success else { return }
        let entry = CalorieEntry(
            food: recipe.name + " (optimized)",
            calories: r.totalCalories.rounded(),
            protein: r.totalProtein,
            carbs: r.totalCarbs,
            fat: r.totalFat,
            healthScore: healthScore == 0 ? nil : healthScore,
            time: DateHelpers.timeString(from: Date()),
            date: DateHelpers.startOfDay()
        )
        modelContext.insert(entry)
        recipe.lastUsedDate = Date()
    }

    private func fmt1(_ v: Double) -> String { String(format: "%.1f", v) }
    private func fmt0(_ v: Double) -> String { String(format: "%.0f", v) }
}

// MARK: - Macro constraint row

private struct MacroConstraintRow: View {
    let label: String
    let unit: String
    @Binding var useMin: Bool;  @Binding var minText: String
    @Binding var useMax: Bool;  @Binding var maxText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.bold())
            HStack(spacing: 12) {
                Toggle(isOn: $useMin) {
                    Text("Min").font(.caption)
                }
                .toggleStyle(.button)
                .tint(.blue)
                if useMin {
                    TextField("0", text: $minText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 70)
                    Text(unit).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(isOn: $useMax) {
                    Text("Max").font(.caption)
                }
                .toggleStyle(.button)
                .tint(.red)
                if useMax {
                    TextField("0", text: $maxText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 70)
                    Text(unit).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Result view

private struct OptimizerResultView: View {
    let result: OptimizerResult
    let recipeName: String
    @Binding var healthScore: Int
    let onLog: () -> Void

    var body: some View {
        VStack(spacing: 14) {

            GroupBox("Optimized Result") {
                HStack(spacing: 0) {
                    MacroPill(label: "Calories", value: result.totalCalories, unit: "kcal", color: .primary)
                    MacroPill(label: "Protein",  value: result.totalProtein,  unit: "g",    color: .blue)
                    MacroPill(label: "Carbs",    value: result.totalCarbs,    unit: "g",    color: .orange)
                    MacroPill(label: "Fat",      value: result.totalFat,      unit: "g",    color: .pink)
                }
            }

            GroupBox("Ingredient Breakdown") {
                VStack(spacing: 8) {
                    ForEach(result.items, id: \.name) { item in
                        HStack(spacing: 4) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).font(.subheadline)
                                HStack(spacing: 6) {
                                    Text("\(fmt0(item.baseAmount))\(item.unit)")
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "arrow.right")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text("\(fmt0(item.optimizedAmount))\(item.unit)")
                                        .foregroundStyle(deltaColor(item))
                                        .fontWeight(.semibold)
                                }
                                .font(.caption)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(Int(item.calories)) kcal").font(.caption.bold())
                                Text("P\(fmt1(item.protein)) C\(fmt1(item.carbs)) F\(fmt1(item.fat))")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        if item.name != result.items.last?.name { Divider() }
                    }
                }
            }

            GroupBox("Health Score (optional)") {
                HStack {
                    Text("Score")
                    Spacer()
                    Picker("", selection: $healthScore) {
                        Text("None").tag(0)
                        ForEach(1...10, id: \.self) { Text("\($0)/10").tag($0) }
                    }
                    .pickerStyle(.menu)
                }
            }

            Button(action: onLog) {
                HStack {
                    Spacer()
                    Label("Add to Today — \(Int(result.totalCalories)) kcal",
                          systemImage: "plus.circle.fill")
                        .font(.headline)
                    Spacer()
                }
                .padding()
                .background(Color.orange)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func deltaColor(_ item: OptimizerResult.ItemResult) -> Color {
        let d = item.optimizedAmount - item.baseAmount
        if abs(d) < 0.5 { return .primary }
        return d > 0 ? .green : .orange
    }
    private func fmt0(_ v: Double) -> String { String(format: "%.0f", v) }
    private func fmt1(_ v: Double) -> String { String(format: "%.1f", v) }
}

private struct MacroPill: View {
    let label: String; let value: Double; let unit: String; let color: Color
    var body: some View {
        VStack(spacing: 2) {
            Text(unit == "kcal" ? "\(Int(value))" : String(format: "%.1f", value))
                .font(.title3.bold()).foregroundStyle(color)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
