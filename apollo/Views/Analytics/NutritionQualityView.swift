import SwiftUI

struct NutritionQualityView: View {
    let entries: [CalorieEntry]

    private var dayScore: Double {
        let scored = entries.filter { $0.healthScore != nil }
        guard !scored.isEmpty else { return 0 }
        let totalWeighted = scored.reduce(0.0) { $0 + Double($1.healthScore!) * Double($1.calories) }
        let totalCals = scored.reduce(0.0) { $0 + Double($1.calories) }
        guard totalCals > 0 else { return 0 }
        return totalWeighted / totalCals
    }

    private var tiers: (quality: Double, moderate: Double, low: Double) {
        let scored = entries.filter { $0.healthScore != nil }
        guard !scored.isEmpty else { return (0, 0, 0) }
        let total = Double(scored.count)
        let q = Double(scored.filter { ($0.healthScore ?? 0) >= 7 }.count) / total * 100
        let m = Double(scored.filter { ($0.healthScore ?? 0) >= 4 && ($0.healthScore ?? 0) <= 6 }.count) / total * 100
        let l = Double(scored.filter { ($0.healthScore ?? 0) <= 3 }.count) / total * 100
        return (q, m, l)
    }

    private var scoredEntries: [CalorieEntry] {
        entries.filter { $0.healthScore != nil }
    }

    var body: some View {
        if !scoredEntries.isEmpty {
            Section("Nutrition Quality") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Day Score")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text(String(format: "%.1f / 10", dayScore))
                            .font(.subheadline.bold())
                            .foregroundStyle(scoreColor(dayScore))
                    }

                    ProgressView(value: dayScore, total: 10)
                        .tint(scoreColor(dayScore))

                    Divider()

                    Text("Quality Tiers")
                        .font(.subheadline.weight(.medium))

                    GeometryReader { geo in
                        HStack(spacing: 0) {
                            if tiers.quality > 0 {
                                Rectangle()
                                    .fill(.green)
                                    .frame(width: geo.size.width * tiers.quality / 100)
                            }
                            if tiers.moderate > 0 {
                                Rectangle()
                                    .fill(.orange)
                                    .frame(width: geo.size.width * tiers.moderate / 100)
                            }
                            if tiers.low > 0 {
                                Rectangle()
                                    .fill(.red)
                                    .frame(width: geo.size.width * tiers.low / 100)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .frame(height: 14)

                    HStack(spacing: 16) {
                        TierLabel(color: .green, label: "Quality (7-10)", pct: tiers.quality)
                        TierLabel(color: .orange, label: "Moderate (4-6)", pct: tiers.moderate)
                        TierLabel(color: .red, label: "Low (1-3)", pct: tiers.low)
                    }
                    .font(.caption2)
                }
                .padding(.vertical, 4)
            }

            Section("Per-Meal Scores") {
                ForEach(scoredEntries) { entry in
                    HStack {
                        Text(entry.food)
                        Spacer()
                        Text("\(Int(entry.calories)) kcal")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                        HStack(spacing: 2) {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(scoreColor(Double(entry.healthScore ?? 0)))
                            Text("\(entry.healthScore ?? 0)")
                                .font(.subheadline.bold())
                        }
                    }
                }
            }
        }
    }

    private func scoreColor(_ score: Double) -> Color {
        switch score {
        case 7...10: return .green
        case 4..<7: return .orange
        default: return .red
        }
    }
}

private struct TierLabel: View {
    let color: Color
    let label: String
    let pct: Double

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text("\(label): \(pct, specifier: "%.0f")%")
        }
    }
}
