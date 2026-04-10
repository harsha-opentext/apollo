import SwiftUI
import SwiftData
import Charts

struct AnalyticsView: View {
    @Query(sort: \CalorieEntry.timestamp, order: .reverse) private var allEntries: [CalorieEntry]
    @State private var selectedDate: Date = DateHelpers.startOfDay()

    private var entriesForDate: [CalorieEntry] {
        allEntries.filter { DateHelpers.isSameDay($0.date, selectedDate) }
    }

    private var totalCalories: Int {
        Int(entriesForDate.reduce(0) { $0 + $1.calories })
    }

    var body: some View {
        List {
            Section {
                DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
            }

            if entriesForDate.isEmpty {
                ContentUnavailableView("No data", systemImage: "chart.pie",
                                       description: Text("No entries for \(DateHelpers.readableDate(selectedDate))"))
            } else {
                MealDistributionChart(entries: entriesForDate, totalCalories: totalCalories)
                MacroDistributionChart(entries: entriesForDate)
                NutritionQualityView(entries: entriesForDate)
            }
        }
        .navigationTitle("Analytics")
    }
}

#Preview {
    NavigationStack {
        AnalyticsView()
    }
    .modelContainer(for: CalorieEntry.self, inMemory: true)
}
