import SwiftUI
import Charts

struct MacroDistributionChart: View {
    let entries: [CalorieEntry]

    private var macroData: [MacroSlice] {
        let totalProtein = entries.compactMap(\.protein).reduce(0, +)
        let totalCarbs = entries.compactMap(\.carbs).reduce(0, +)
        let totalFat = entries.compactMap(\.fat).reduce(0, +)

        // Convert grams to calories: protein 4, carbs 4, fat 9
        let proteinCal = totalProtein * 4
        let carbsCal = totalCarbs * 4
        let fatCal = totalFat * 9

        guard proteinCal + carbsCal + fatCal > 0 else { return [] }

        return [
            MacroSlice(name: "Protein", grams: totalProtein, calories: proteinCal, color: .blue),
            MacroSlice(name: "Carbs", grams: totalCarbs, calories: carbsCal, color: .orange),
            MacroSlice(name: "Fat", grams: totalFat, calories: fatCal, color: .red),
        ]
    }

    var body: some View {
        if !macroData.isEmpty {
            Section("Macro Distribution") {
                VStack(spacing: 16) {
                    Chart(macroData) { macro in
                        SectorMark(
                            angle: .value("Calories", macro.calories),
                            innerRadius: .ratio(0.5),
                            angularInset: 1
                        )
                        .foregroundStyle(macro.color)
                        .cornerRadius(4)
                    }
                    .chartLegend(.hidden)
                    .frame(height: 200)
                    .overlay {
                        let total = macroData.reduce(0) { $0 + $1.calories }
                        VStack(spacing: 2) {
                            Text("\(Int(total))")
                                .font(.title2.bold())
                            Text("macro kcal")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 0) {
                        ForEach(macroData) { macro in
                            let total = macroData.reduce(0.0) { $0 + $1.calories }
                            let pct = total > 0 ? macro.calories / total * 100 : 0
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(macro.color)
                                    .frame(width: 10, height: 10)
                                Text("\(macro.grams, specifier: "%.0f")g")
                                    .font(.title3.bold())
                                Text(macro.name)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("\(pct, specifier: "%.0f")%")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }
}

private struct MacroSlice: Identifiable {
    let id = UUID()
    let name: String
    let grams: Double
    let calories: Double
    let color: Color
}
