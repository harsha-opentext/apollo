import SwiftUI
import SwiftData

struct EditEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var entry: CalorieEntry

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

            Section {
                Button(role: .destructive) {
                    modelContext.delete(entry)
                    dismiss()
                } label: {
                    HStack {
                        Spacer()
                        Label("Delete Entry", systemImage: "trash")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle("Edit Entry")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { saveChanges() }
                    .disabled(food.trimmingCharacters(in: .whitespaces).isEmpty || Double(calories) == nil)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .onAppear { loadEntry() }
    }

    private func loadEntry() {
        food = entry.food
        calories = String(format: "%.0f", entry.calories)
        protein = entry.protein.map { String(format: "%.0f", $0) } ?? ""
        carbs = entry.carbs.map { String(format: "%.0f", $0) } ?? ""
        fat = entry.fat.map { String(format: "%.0f", $0) } ?? ""
        healthScore = entry.healthScore ?? 0

        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        if let parsed = formatter.date(from: entry.time) {
            let cal = Calendar.current
            var comps = cal.dateComponents([.year, .month, .day], from: entry.date)
            let timeComps = cal.dateComponents([.hour, .minute], from: parsed)
            comps.hour = timeComps.hour
            comps.minute = timeComps.minute
            time = cal.date(from: comps) ?? Date()
        }
    }

    private func saveChanges() {
        guard let cals = Double(calories) else { return }
        entry.food = food.trimmingCharacters(in: .whitespaces)
        entry.calories = cals
        entry.protein = Double(protein)
        entry.carbs = Double(carbs)
        entry.fat = Double(fat)
        entry.healthScore = healthScore > 0 ? healthScore : nil
        entry.time = DateHelpers.timeString(from: time)
        dismiss()
    }
}
