import SwiftUI
import SwiftData

struct EntryRowView: View {
    let entry: CalorieEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.food)
                    .font(.body.weight(.medium))
                Spacer()
                Text("\(Int(entry.calories)) kcal")
                    .font(.subheadline.bold())
                    .foregroundStyle(.orange)
            }

            HStack(spacing: 12) {
                Label(entry.time, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let p = entry.protein {
                    MacroBadge(label: "P", value: p, color: .blue)
                }
                if let c = entry.carbs {
                    MacroBadge(label: "C", value: c, color: .orange)
                }
                if let f = entry.fat {
                    MacroBadge(label: "F", value: f, color: .red)
                }
                if let hs = entry.healthScore {
                    Spacer()
                    HStack(spacing: 2) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(healthScoreColor(hs))
                        Text("\(hs)")
                            .font(.caption.bold())
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func healthScoreColor(_ score: Int) -> Color {
        switch score {
        case 7...10: return .green
        case 4...6: return .orange
        default: return .red
        }
    }
}

private struct MacroBadge: View {
    let label: String
    let value: Double
    let color: Color

    var body: some View {
        Text("\(label) \(value, specifier: "%.0f")g")
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}

#Preview {
    List {
        EntryRowView(entry: CalorieEntry(
            food: "Grilled Chicken",
            calories: 350.0,
            protein: 45,
            carbs: 15,
            fat: 12,
            healthScore: 8,
            time: "12:30 PM",
            date: DateHelpers.startOfDay()
        ))
    }
    .modelContainer(for: CalorieEntry.self, inMemory: true)
}
