import SwiftUI

struct HistoryStatsBar: View {
    let entries: [CalorieEntry]

    private var totalCalories: Int {
        Int(entries.reduce(0) { $0 + $1.calories })
    }

    private var uniqueDays: Int {
        Set(entries.map { DateHelpers.dateString(from: $0.date) }).count
    }

    private var avgCaloriesPerDay: Int {
        guard uniqueDays > 0 else { return 0 }
        return totalCalories / uniqueDays
    }

    private var totalProtein: Double {
        entries.compactMap(\.protein).reduce(0, +)
    }

    private var totalCarbs: Double {
        entries.compactMap(\.carbs).reduce(0, +)
    }

    private var totalFat: Double {
        entries.compactMap(\.fat).reduce(0, +)
    }

    private var avgProteinPerDay: Double {
        guard uniqueDays > 0 else { return 0 }
        return totalProtein / Double(uniqueDays)
    }

    private var avgCarbsPerDay: Double {
        guard uniqueDays > 0 else { return 0 }
        return totalCarbs / Double(uniqueDays)
    }

    private var avgFatPerDay: Double {
        guard uniqueDays > 0 else { return 0 }
        return totalFat / Double(uniqueDays)
    }

    var body: some View {
        Section("Summary") {
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible()),
            ], spacing: 12) {
                StatCell(label: "Entries", value: "\(entries.count)")
                StatCell(label: "Total kcal", value: "\(totalCalories)")
                StatCell(label: "Avg/day", value: "\(avgCaloriesPerDay)")
                StatCell(label: "Avg Protein", value: String(format: "%.0fg", avgProteinPerDay))
                StatCell(label: "Avg Carbs", value: String(format: "%.0fg", avgCarbsPerDay))
                StatCell(label: "Avg Fat", value: String(format: "%.0fg", avgFatPerDay))
            }
            .padding(.vertical, 4)
        }
    }
}

private struct StatCell: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
