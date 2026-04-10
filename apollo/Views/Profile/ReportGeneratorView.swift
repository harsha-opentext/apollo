import SwiftUI
import SwiftData
import Charts

struct ReportGeneratorView: View {
    @Query(sort: \CalorieEntry.date) private var allEntries: [CalorieEntry]
    @Query(sort: \WeightEntry.date) private var allWeights: [WeightEntry]
    @AppStorage("dailyCalorieBudget") private var dailyBudget: Int = 2000

    @State private var startDate: Date = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
    @State private var endDate: Date = Date()
    @State private var report: NutritionReport?

    var body: some View {
        List {
            Section("Date Range") {
                DatePicker("From", selection: $startDate, displayedComponents: .date)
                DatePicker("To", selection: $endDate, displayedComponents: .date)

                Button {
                    generateReport()
                } label: {
                    HStack {
                        Spacer()
                        Label("Generate Report", systemImage: "doc.text.magnifyingglass")
                            .font(.headline)
                        Spacer()
                    }
                }
                .buttonStyle(.glassProminent)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if let r = report {
                // Overview
                Section("Overview") {
                    ReportRow(label: "Period", value: "\(r.dayCount) days")
                    ReportRow(label: "Active Days", value: "\(r.activeDays) / \(r.dayCount)")
                    ReportRow(label: "Total Entries", value: "\(r.totalEntries)")
                    ReportRow(label: "Total Calories", value: "\(Int(r.totalCalories)) kcal")
                }

                // Daily Averages
                Section("Daily Averages") {
                    ReportRow(label: "Avg Calories/Day", value: "\(Int(r.avgCaloriesPerDay)) kcal", highlight: true)
                    ReportRow(label: "Avg Entries/Day", value: String(format: "%.1f", r.avgEntriesPerDay))
                    if let p = r.avgProteinPerDay { ReportRow(label: "Avg Protein/Day", value: "\(Int(p))g") }
                    if let c = r.avgCarbsPerDay { ReportRow(label: "Avg Carbs/Day", value: "\(Int(c))g") }
                    if let f = r.avgFatPerDay { ReportRow(label: "Avg Fat/Day", value: "\(Int(f))g") }
                }

                // Budget Adherence
                Section("Budget Adherence") {
                    ReportRow(label: "Daily Budget", value: "\(dailyBudget) kcal")
                    ReportRow(label: "Days Under Budget", value: "\(r.daysUnderBudget) / \(r.activeDays)")
                    ReportRow(label: "Days Over Budget", value: "\(r.daysOverBudget) / \(r.activeDays)")
                    ReportRow(label: "Adherence Rate", value: "\(r.adherencePercent)%", highlight: true)

                    // Mini chart
                    Chart(r.dailyCalories, id: \.date) { day in
                        BarMark(
                            x: .value("Date", day.date, unit: .day),
                            y: .value("Calories", day.calories)
                        )
                        .foregroundStyle(day.calories > Double(dailyBudget) ? .red : .green)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading)
                    }
                    .frame(height: 150)
                }

                // Extremes
                Section("Highlights") {
                    if let best = r.lowestDay {
                        ReportRow(label: "Lowest Day", value: "\(DateHelpers.readableDate(best.date)) — \(Int(best.calories)) kcal")
                    }
                    if let worst = r.highestDay {
                        ReportRow(label: "Highest Day", value: "\(DateHelpers.readableDate(worst.date)) — \(Int(worst.calories)) kcal")
                    }
                    if let fav = r.mostFrequentFood {
                        ReportRow(label: "Most Logged Meal", value: "\(fav.food) (\(fav.count)×)")
                    }
                }

                // Weight
                if let ws = r.weightSummary {
                    Section("Weight") {
                        ReportRow(label: "Start Weight", value: String(format: "%.1f kg", ws.startWeight))
                        ReportRow(label: "End Weight", value: String(format: "%.1f kg", ws.endWeight))
                        let delta = ws.endWeight - ws.startWeight
                        ReportRow(label: "Change", value: String(format: "%+.1f kg", delta), highlight: true)
                        ReportRow(label: "Measurements", value: "\(ws.count) entries")
                    }
                }

                // Meal Timing
                if !r.mealTimingDistribution.isEmpty {
                    Section("Meal Timing") {
                        Chart(r.mealTimingDistribution, id: \.period) { item in
                            BarMark(
                                x: .value("Calories", item.calories),
                                y: .value("Period", item.period)
                            )
                            .foregroundStyle(by: .value("Period", item.period))
                        }
                        .chartLegend(.hidden)
                        .frame(height: 120)

                        ForEach(r.mealTimingDistribution, id: \.period) { item in
                            ReportRow(label: item.period, value: "\(Int(item.calories)) kcal avg (\(item.count) meals)")
                        }
                    }
                }

                // Health Score
                if let avgScore = r.avgHealthScore {
                    Section("Nutrition Quality") {
                        ReportRow(label: "Avg Health Score", value: String(format: "%.1f / 10", avgScore), highlight: true)
                        if let best = r.bestScoredFood {
                            ReportRow(label: "Best Scored", value: "\(best.food) (\(best.score)/10)")
                        }
                    }
                }

                // Share
                Section {
                    ShareLink(item: r.summaryText) {
                        HStack {
                            Spacer()
                            Label("Share Report", systemImage: "square.and.arrow.up")
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .buttonStyle(.glass)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("Report")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func generateReport() {
        let start = DateHelpers.startOfDay(startDate)
        let end = DateHelpers.startOfDay(endDate).addingTimeInterval(86400)

        let entries = allEntries.filter { $0.date >= start && $0.date < end }
        let weights = allWeights.filter { $0.date >= start && $0.date < end }.sorted { $0.date < $1.date }
        let dayCount = max(1, DateHelpers.daysBetween(start, end))

        // Group by date
        let grouped = Dictionary(grouping: entries) { DateHelpers.startOfDay($0.date) }
        let activeDays = grouped.count

        let totalCals = entries.reduce(0.0) { $0 + $1.calories }
        let avgCalsPerDay = activeDays > 0 ? totalCals / Double(activeDays) : 0

        // Daily calories
        let dailyCals: [DayCalories] = grouped.map { (date, dayEntries) in
            DayCalories(date: date, calories: dayEntries.reduce(0) { $0 + $1.calories })
        }.sorted { $0.date < $1.date }

        // Budget
        let under = dailyCals.filter { $0.calories <= Double(dailyBudget) }.count
        let over = dailyCals.filter { $0.calories > Double(dailyBudget) }.count
        let adherence = activeDays > 0 ? Int(Double(under) / Double(activeDays) * 100) : 0

        // Macros
        let proteinDays = grouped.compactMap { (_, es) -> Double? in
            let sum = es.compactMap(\.protein).reduce(0, +)
            return sum > 0 ? sum : nil
        }
        let carbsDays = grouped.compactMap { (_, es) -> Double? in
            let sum = es.compactMap(\.carbs).reduce(0, +)
            return sum > 0 ? sum : nil
        }
        let fatDays = grouped.compactMap { (_, es) -> Double? in
            let sum = es.compactMap(\.fat).reduce(0, +)
            return sum > 0 ? sum : nil
        }

        // Most frequent food
        let foodCounts = Dictionary(grouping: entries) { $0.food.lowercased() }
            .mapValues { $0.count }
            .sorted { $0.value > $1.value }
        let topFood = foodCounts.first.map { FoodCount(food: entries.first { $0.food.lowercased() == $0.food.lowercased() }?.food ?? $0.key, count: $0.value) }
        // Fix: get proper cased name
        let topFoodFixed: FoodCount? = {
            guard let top = foodCounts.first else { return nil }
            let name = entries.first { $0.food.lowercased() == top.key }?.food ?? top.key
            return FoodCount(food: name, count: top.value)
        }()

        // Meal timing
        let timingGroups: [(String, ClosedRange<Int>)] = [
            ("Morning (6-11)", 6...11),
            ("Afternoon (11-15)", 11...15),
            ("Evening (15-20)", 15...20),
            ("Night (20-6)", 20...23),
        ]
        var timingDist: [MealTiming] = []
        for (label, range) in timingGroups {
            let matching = entries.filter { hourFromTime($0.time).map { range.contains($0) } ?? false }
            if !matching.isEmpty {
                timingDist.append(MealTiming(
                    period: label,
                    calories: matching.reduce(0) { $0 + $1.calories } / Double(max(1, activeDays)),
                    count: matching.count
                ))
            }
        }

        // Health score
        let scores = entries.compactMap(\.healthScore)
        let avgHS: Double? = scores.isEmpty ? nil : Double(scores.reduce(0, +)) / Double(scores.count)
        let bestScored: ScoredFood? = entries
            .filter { $0.healthScore != nil }
            .sorted { ($0.healthScore ?? 0) > ($1.healthScore ?? 0) }
            .first
            .map { ScoredFood(food: $0.food, score: $0.healthScore!) }

        // Weight
        let weightSummary: WeightSummary? = {
            guard let first = weights.first, let last = weights.last else { return nil }
            return WeightSummary(startWeight: first.weightKg, endWeight: last.weightKg, count: weights.count)
        }()

        report = NutritionReport(
            dayCount: dayCount,
            activeDays: activeDays,
            totalEntries: entries.count,
            totalCalories: totalCals,
            avgCaloriesPerDay: avgCalsPerDay,
            avgEntriesPerDay: activeDays > 0 ? Double(entries.count) / Double(activeDays) : 0,
            avgProteinPerDay: proteinDays.isEmpty ? nil : proteinDays.reduce(0, +) / Double(proteinDays.count),
            avgCarbsPerDay: carbsDays.isEmpty ? nil : carbsDays.reduce(0, +) / Double(carbsDays.count),
            avgFatPerDay: fatDays.isEmpty ? nil : fatDays.reduce(0, +) / Double(fatDays.count),
            daysUnderBudget: under,
            daysOverBudget: over,
            adherencePercent: adherence,
            dailyCalories: dailyCals,
            lowestDay: dailyCals.min(by: { $0.calories < $1.calories }),
            highestDay: dailyCals.max(by: { $0.calories < $1.calories }),
            mostFrequentFood: topFoodFixed,
            weightSummary: weightSummary,
            mealTimingDistribution: timingDist,
            avgHealthScore: avgHS,
            bestScoredFood: bestScored,
            startDate: start,
            endDate: end,
            budget: dailyBudget
        )
    }

    private func hourFromTime(_ time: String) -> Int? {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.locale = Locale(identifier: "en_US_POSIX")
        guard let d = f.date(from: time) else { return nil }
        return Calendar.current.component(.hour, from: d)
    }
}

// MARK: - Report Row

private struct ReportRow: View {
    let label: String
    let value: String
    var highlight: Bool = false

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(highlight ? .body.bold() : .body)
                .foregroundStyle(highlight ? .primary : .secondary)
        }
    }
}

// MARK: - Report Model

struct NutritionReport {
    let dayCount: Int
    let activeDays: Int
    let totalEntries: Int
    let totalCalories: Double
    let avgCaloriesPerDay: Double
    let avgEntriesPerDay: Double
    let avgProteinPerDay: Double?
    let avgCarbsPerDay: Double?
    let avgFatPerDay: Double?
    let daysUnderBudget: Int
    let daysOverBudget: Int
    let adherencePercent: Int
    let dailyCalories: [DayCalories]
    let lowestDay: DayCalories?
    let highestDay: DayCalories?
    let mostFrequentFood: FoodCount?
    let weightSummary: WeightSummary?
    let mealTimingDistribution: [MealTiming]
    let avgHealthScore: Double?
    let bestScoredFood: ScoredFood?
    let startDate: Date
    let endDate: Date
    let budget: Int

    var summaryText: String {
        var lines = [
            "🍎 Apollo Nutrition Report",
            "📅 \(DateHelpers.readableDate(startDate)) — \(DateHelpers.readableDate(endDate))",
            "",
            "📊 Overview",
            "  Period: \(dayCount) days (\(activeDays) active)",
            "  Total entries: \(totalEntries)",
            "  Total calories: \(Int(totalCalories)) kcal",
            "  Avg calories/day: \(Int(avgCaloriesPerDay)) kcal",
            "",
            "🎯 Budget Adherence",
            "  Budget: \(budget) kcal/day",
            "  Under budget: \(daysUnderBudget) days",
            "  Over budget: \(daysOverBudget) days",
            "  Adherence: \(adherencePercent)%",
        ]

        if let p = avgProteinPerDay, let c = avgCarbsPerDay, let f = avgFatPerDay {
            lines += ["", "🥩 Macros (daily avg)", "  Protein: \(Int(p))g | Carbs: \(Int(c))g | Fat: \(Int(f))g"]
        }

        if let ws = weightSummary {
            let delta = ws.endWeight - ws.startWeight
            lines += ["", "⚖️ Weight", "  \(String(format: "%.1f", ws.startWeight)) → \(String(format: "%.1f", ws.endWeight)) kg (\(String(format: "%+.1f", delta)))"]
        }

        if let hs = avgHealthScore {
            lines += ["", "💚 Health Score: \(String(format: "%.1f", hs)) / 10"]
        }

        return lines.joined(separator: "\n")
    }
}

struct DayCalories {
    let date: Date
    let calories: Double
}

struct FoodCount {
    let food: String
    let count: Int
}

struct WeightSummary {
    let startWeight: Double
    let endWeight: Double
    let count: Int
}

struct MealTiming {
    let period: String
    let calories: Double
    let count: Int
}

struct ScoredFood {
    let food: String
    let score: Int
}
