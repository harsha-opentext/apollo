import SwiftUI
import Charts

struct WeightChartView: View {
    let weights: [WeightEntry]
    @State private var selectedDate: Date?

    private var sorted: [WeightEntry] {
        weights.sorted { $0.date < $1.date }
    }

    private var selectedEntry: WeightEntry? {
        guard let selectedDate else { return nil }
        return sorted.min(by: {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        })
    }

    var body: some View {
        if sorted.count < 2 {
            ContentUnavailableView("Not enough data", systemImage: "chart.xyaxis.line",
                                   description: Text("Log weight on at least 2 days to see trends"))
        } else {
            VStack(spacing: 0) {
                if let entry = selectedEntry {
                    HStack {
                        Text(DateHelpers.readableDate(entry.date))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(entry.weightKg, specifier: "%.1f") kg")
                            .font(.title3.bold())
                            .foregroundStyle(.blue)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }

                Chart {
                    ForEach(sorted) { entry in
                        LineMark(
                            x: .value("Date", entry.date),
                            y: .value("Weight", entry.weightKg)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(.blue.gradient)

                        PointMark(
                            x: .value("Date", entry.date),
                            y: .value("Weight", entry.weightKg)
                        )
                        .foregroundStyle(.blue)
                    }

                    if let entry = selectedEntry {
                        RuleMark(x: .value("Selected", entry.date))
                            .foregroundStyle(.blue.opacity(0.3))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, spacing: 4) {
                                Text("\(entry.weightKg, specifier: "%.1f")")
                                    .font(.caption.bold())
                                    .foregroundStyle(.blue)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
                            }
                    }
                }
                .chartYAxisLabel("kg")
                .chartYScale(domain: yDomain)
                .chartXSelection(value: $selectedDate)
                .padding()
            }
        }
    }

    private var yDomain: ClosedRange<Double> {
        let values = sorted.map(\.weightKg)
        let minW = (values.min() ?? 50) - 2
        let maxW = (values.max() ?? 100) + 2
        return minW...maxW
    }
}
