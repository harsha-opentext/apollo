import SwiftUI
import SwiftData

struct WeightFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WeightEntry.date, order: .reverse) private var weightEntries: [WeightEntry]
    @AppStorage("draft.weight") private var weightInput: String = ""

    private var todayWeight: WeightEntry? {
        weightEntries.first { DateHelpers.isSameDay($0.date, Date()) }
    }

    var body: some View {
        Section("Today's Weight") {
            if let existing = todayWeight {
                HStack {
                    Label("\(existing.weightKg, specifier: "%.1f") kg", systemImage: "scalemass.fill")
                        .font(.title3.bold())
                    Spacer()
                    Button("Edit") {
                        weightInput = String(format: "%.1f", existing.weightKg)
                    }
                    .font(.subheadline)
                }
            }

            HStack {
                TextField("Weight in kg", text: $weightInput)
                    .keyboardType(.decimalPad)
                Text("kg")
                    .foregroundStyle(.secondary)
            }

            Button {
                saveWeight()
            } label: {
                HStack {
                    Spacer()
                    Label(todayWeight != nil ? "Update Weight" : "Save Weight", systemImage: "scalemass.fill")
                        .font(.headline)
                    Spacer()
                }
            }
            .disabled(Double(weightInput) == nil)
            .buttonStyle(.glassProminent)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }

        if !weightEntries.isEmpty {
            Section("Recent Weights") {
                ForEach(weightEntries.prefix(5)) { entry in
                    HStack {
                        Text(DateHelpers.readableDate(entry.date))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(entry.weightKg, specifier: "%.1f") kg")
                            .font(.body.bold())
                    }
                }
            }
        }
    }

    private func saveWeight() {
        guard let kg = Double(weightInput) else { return }
        let today = DateHelpers.startOfDay()

        if let existing = todayWeight {
            existing.weightKg = kg
            existing.timestamp = Date()
        } else {
            let entry = WeightEntry(weightKg: kg, date: today)
            modelContext.insert(entry)
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        weightInput = ""
    }
}

#Preview {
    List {
        WeightFormView()
    }
    .modelContainer(for: WeightEntry.self, inMemory: true)
}
