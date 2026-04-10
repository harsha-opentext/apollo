import SwiftUI
import Charts

struct MealDistributionChart: View {
    let entries: [CalorieEntry]
    let totalCalories: Int

    private static let palette: [Color] = [.blue, .orange, .green, .red, .purple, .pink, .cyan, .yellow, .mint, .indigo]

    private var chartData: [MealSlice] {
        entries.enumerated().map { (i, e) in
            MealSlice(index: i, time: e.time, food: e.food, calories: e.calories)
        }
    }

    var body: some View {
        Section("Meal Distribution") {
            HStack(alignment: .center, spacing: 16) {
                Chart(chartData) { slice in
                    SectorMark(
                        angle: .value("Calories", slice.calories),
                        innerRadius: .ratio(0.5),
                        angularInset: 1
                    )
                    .foregroundStyle(Self.palette[slice.index % Self.palette.count])
                    .cornerRadius(4)
                }
                .chartLegend(.hidden)
                .frame(width: 160, height: 160)

                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(totalCalories)")
                            .font(.title.bold())
                        Text("total kcal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 4)

                    ForEach(chartData) { slice in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Self.palette[slice.index % Self.palette.count])
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(slice.time)
                                    .font(.caption.bold())
                                Text("\(slice.food) · \(Int(slice.calories))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 8)
        }
    }
}

private struct MealSlice: Identifiable {
    let id: Int
    let index: Int
    let time: String
    let food: String
    let calories: Double

    init(index: Int, time: String, food: String, calories: Double) {
        self.id = index
        self.index = index
        self.time = time
        self.food = food
        self.calories = calories
    }
}
