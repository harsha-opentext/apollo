import SwiftUI
import SwiftData

struct EntryFormView: View {
    @Environment(\.modelContext) private var modelContext
    @FocusState private var focusedField: Bool
    @AppStorage("draft.food") private var food: String = ""
    @AppStorage("draft.calories") private var calories: String = ""
    @AppStorage("draft.showMacros") private var showMacros: Bool = false
    @AppStorage("draft.protein") private var protein: String = ""
    @AppStorage("draft.carbs") private var carbs: String = ""
    @AppStorage("draft.fat") private var fat: String = ""
    @AppStorage("draft.healthScore") private var healthScore: Int = 0
    @State private var time: Date = Date()

    var body: some View {
        Section("Meal") {
            TextField("Food name", text: $food)
                .textInputAutocapitalization(.words)

            HStack {
                TextField("Calories", text: $calories)
                    .keyboardType(.decimalPad)
                    .focused($focusedField)
                Text("kcal")
                    .foregroundStyle(.secondary)
            }

            DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
        }

        Section {
            DisclosureGroup("Macros", isExpanded: $showMacros) {
                HStack(spacing: 12) {
                    MacroField(label: "Protein", value: $protein, unit: "g")
                    MacroField(label: "Carbs", value: $carbs, unit: "g")
                    MacroField(label: "Fat", value: $fat, unit: "g")
                }

                if showMacros {
                    Picker("Health Score", selection: $healthScore) {
                        Text("None").tag(0)
                        ForEach(1...10, id: \.self) { score in
                            Text("\(score)").tag(score)
                        }
                    }
                }
            }
        }

        Section {
            Button {
                addEntry()
            } label: {
                HStack {
                    Spacer()
                    Label("Add Entry", systemImage: "plus.circle.fill")
                        .font(.headline)
                    Spacer()
                }
            }
            .disabled(food.trimmingCharacters(in: .whitespaces).isEmpty || Double(calories) == nil)
            .buttonStyle(.glassProminent)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private func addEntry() {
        guard let cals = Double(calories), !food.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let now = Date()
        let entry = CalorieEntry(
            food: food.trimmingCharacters(in: .whitespaces),
            calories: cals,
            protein: Double(protein),
            carbs: Double(carbs),
            fat: Double(fat),
            healthScore: healthScore > 0 ? healthScore : nil,
            time: DateHelpers.timeString(from: time),
            date: DateHelpers.startOfDay(now),
            timestamp: now
        )
        withAnimation {
            modelContext.insert(entry)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        resetForm()
    }

    private func resetForm() {
        food = ""
        calories = ""
        protein = ""
        carbs = ""
        fat = ""
        healthScore = 0
        time = Date()
    }
}

private struct MacroField: View {
    let label: String
    @Binding var value: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 2) {
                TextField("0", text: $value)
                    .keyboardType(.decimalPad)
                    .frame(maxWidth: .infinity)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    List {
        EntryFormView()
    }
    .modelContainer(for: CalorieEntry.self, inMemory: true)
}
