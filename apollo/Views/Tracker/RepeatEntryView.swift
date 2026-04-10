import SwiftUI
import SwiftData

struct RepeatEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let source: CalorieEntry

    @State private var food: String = ""
    @State private var calories: String = ""
    @State private var protein: String = ""
    @State private var carbs: String = ""
    @State private var fat: String = ""
    @State private var healthScore: Int = 0
    @State private var time: Date = Date()

    var body: some View {
        Form {
            Section("Meal") {
                TextField("Food name", text: $food)
                    .textInputAutocapitalization(.words)
                HStack {
                    TextField("Calories", text: $calories)
                        .keyboardType(.decimalPad)
                    Text("kcal").foregroundStyle(.secondary)
                }
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
            }

            Section("Macros") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading) {
                        Text("Protein").font(.caption).foregroundStyle(.secondary)
                        TextField("0", text: $protein).keyboardType(.decimalPad)
                    }
                    VStack(alignment: .leading) {
                        Text("Carbs").font(.caption).foregroundStyle(.secondary)
                        TextField("0", text: $carbs).keyboardType(.decimalPad)
                    }
                    VStack(alignment: .leading) {
                        Text("Fat").font(.caption).foregroundStyle(.secondary)
                        TextField("0", text: $fat).keyboardType(.decimalPad)
                    }
                }
                Picker("Health Score", selection: $healthScore) {
                    Text("None").tag(0)
                    ForEach(1...10, id: \.self) { Text("\($0)").tag($0) }
                }
            }
        }
        .navigationTitle("Add to Today")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") { saveEntry() }
                    .disabled(food.trimmingCharacters(in: .whitespaces).isEmpty || Double(calories) == nil)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .onAppear { loadFromSource() }
    }

    private func loadFromSource() {
        food = source.food
        calories = String(format: "%.0f", source.calories)
        protein = source.protein.map { String(format: "%.0f", $0) } ?? ""
        carbs = source.carbs.map { String(format: "%.0f", $0) } ?? ""
        fat = source.fat.map { String(format: "%.0f", $0) } ?? ""
        healthScore = source.healthScore ?? 0
    }

    private func saveEntry() {
        guard let cals = Double(calories) else { return }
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
        modelContext.insert(entry)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        dismiss()
    }
}
