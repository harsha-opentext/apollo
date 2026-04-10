import SwiftUI
import SwiftData

struct CSVImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var step: ImportStep = .input
    @State private var csvText: String = ""
    @State private var parsedEntries: [ParsedEntry] = []
    @State private var parseError: String?
    @State private var importedCount = 0

    enum ImportStep { case input, preview, done }

    private let exampleCSV = """
    date,calories,food,time,protein,carbs,fat,healthScore
    2026-01-15,450,Chicken Salad,12:30 PM,35,20,15,8
    2026-01-15,200,Protein Shake,3:00 PM,30,10,5,7
    2026-01-16,600,Pasta Bolognese,7:00 PM,25,60,18,6
    """

    var body: some View {
        Group {
            switch step {
            case .input:
                inputStep
            case .preview:
                previewStep
            case .done:
                doneStep
            }
        }
        .navigationTitle("CSV Import")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
    }

    // MARK: - Step 1: Input

    private var inputStep: some View {
        Form {
            Section {
                Text("Paste CSV data below. Required columns: **date**, **calories**. Optional: food, time, protein, carbs, fat, healthScore.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Headers are auto-detected. If no headers, columns are assumed as: date, time, food, calories, protein, carbs, fat")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Section("Example Format") {
                Text(exampleCSV.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)

                Button {
                    csvText = exampleCSV.trimmingCharacters(in: .whitespacesAndNewlines)
                } label: {
                    Label("Insert Example", systemImage: "doc.text")
                }
                .font(.subheadline)
            }

            Section("CSV Data") {
                TextEditor(text: $csvText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(minHeight: 150)

                if !csvText.isEmpty {
                    Button("Clear") { csvText = "" }
                        .font(.subheadline)
                        .foregroundStyle(.red)
                }
            }

            if let error = parseError {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.subheadline)
                }
            }

            Section {
                Button {
                    parseCSV()
                } label: {
                    HStack {
                        Spacer()
                        Label("Preview \(Image(systemName: "arrow.right"))", systemImage: "eye")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(csvText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.glassProminent)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    // MARK: - Step 2: Preview with Editing

    private var previewStep: some View {
        Form {
            Section {
                HStack {
                    Text("\(parsedEntries.count) entries ready to import")
                        .font(.subheadline.bold())
                    Spacer()
                    Button {
                        step = .input
                        parseError = nil
                    } label: {
                        Label("Back", systemImage: "arrow.left")
                            .font(.subheadline)
                    }
                }
                Text("Edit or remove any row before importing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach($parsedEntries) { $entry in
                Section {
                    // Main row: food + calories
                    HStack {
                        TextField("Food", text: $entry.food)
                            .textInputAutocapitalization(.words)
                        TextField("Cal", text: Binding(
                            get: { String(format: "%.0f", entry.calories) },
                            set: { entry.calories = Double($0) ?? entry.calories }
                        ))
                        .keyboardType(.decimalPad)
                        .frame(width: 70)
                        .multilineTextAlignment(.trailing)
                        Text("kcal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Date picker
                    DatePicker("Date", selection: Binding(
                        get: { entry.parsedDate ?? Date() },
                        set: { entry.date = DateHelpers.dateString(from: $0) }
                    ), displayedComponents: .date)

                    // Time picker
                    DatePicker("Time", selection: Binding(
                        get: { entry.parsedTime ?? Date() },
                        set: { entry.time = DateHelpers.timeString(from: $0) }
                    ), displayedComponents: .hourAndMinute)

                    // Macros
                    HStack(spacing: 8) {
                        MacroInput(label: "P", value: $entry.protein)
                        MacroInput(label: "C", value: $entry.carbs)
                        MacroInput(label: "F", value: $entry.fat)
                        Divider()
                        HStack(spacing: 4) {
                            Text("Score")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Picker("", selection: Binding(
                                get: { entry.healthScore ?? 0 },
                                set: { entry.healthScore = $0 > 0 ? $0 : nil }
                            )) {
                                Text("—").tag(0)
                                ForEach(1...10, id: \.self) { Text("\($0)").tag($0) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        if let idx = parsedEntries.firstIndex(where: { $0.id == entry.id }) {
                            parsedEntries.remove(at: idx)
                        }
                    } label: {
                        Label("Remove", systemImage: "trash")
                    }
                }
            }

            if !parsedEntries.isEmpty {
                Section {
                    Button {
                        importEntries()
                    } label: {
                        HStack {
                            Spacer()
                            Label("Import \(parsedEntries.count) Entries", systemImage: "square.and.arrow.down.fill")
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
        }
    }

    // MARK: - Step 3: Done

    private var doneStep: some View {
        Form {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.green)
                    Text("Imported \(importedCount) entries")
                        .font(.title3.bold())
                    Text("Your data has been saved.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }

            Section {
                Button {
                    step = .input
                    csvText = ""
                    parsedEntries = []
                    importedCount = 0
                } label: {
                    HStack {
                        Spacer()
                        Label("Import More", systemImage: "plus.circle")
                            .font(.headline)
                        Spacer()
                    }
                }
                .buttonStyle(.glass)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    // MARK: - Parsing

    private func parseCSV() {
        parseError = nil
        parsedEntries = []

        let lines = csvText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else {
            parseError = "Please paste CSV data first."
            return
        }

        let firstRow = lines[0].lowercased()
        let hasHeader = firstRow.contains("date") || firstRow.contains("calor") ||
                        firstRow.contains("food") || firstRow.contains("time")

        var entries: [ParsedEntry] = []

        if hasHeader {
            let headers = parseCSVLine(lines[0]).map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
            let dateIdx = headers.firstIndex { $0.contains("date") }
            let calIdx = headers.firstIndex { $0.contains("calor") }
            let foodIdx = headers.firstIndex { $0.contains("food") }
            let timeIdx = headers.firstIndex { $0.contains("time") }
            let protIdx = headers.firstIndex { $0.contains("prot") }
            let carbIdx = headers.firstIndex { $0.contains("carb") }
            let fatIdx = headers.firstIndex { $0.contains("fat") }
            let healthIdx = headers.firstIndex { $0.contains("score") || $0.contains("health") }

            guard let di = dateIdx, let ci = calIdx else {
                parseError = "No valid rows found. Check your CSV — ensure date and calories columns exist."
                return
            }

            for i in 1..<lines.count {
                let cols = parseCSVLine(lines[i])
                guard cols.count > max(di, ci) else { continue }
                let dateStr = cols[di].trimmingCharacters(in: .whitespaces)
                guard !dateStr.isEmpty, let cals = Double(cols[ci].trimmingCharacters(in: .whitespaces)) else { continue }

                entries.append(ParsedEntry(
                    date: dateStr,
                    calories: cals,
                    food: safeCol(cols, foodIdx) ?? "Imported",
                    time: safeCol(cols, timeIdx) ?? "",
                    protein: safeCol(cols, protIdx).flatMap { Double($0) },
                    carbs: safeCol(cols, carbIdx).flatMap { Double($0) },
                    fat: safeCol(cols, fatIdx).flatMap { Double($0) },
                    healthScore: safeCol(cols, healthIdx).flatMap { Int($0) }
                ))
            }
        } else {
            // No header: assume date, time, food, calories, protein, carbs, fat
            for line in lines {
                let cols = parseCSVLine(line)
                guard cols.count >= 4 else { continue }
                let dateStr = cols[0].trimmingCharacters(in: .whitespaces)
                guard let cals = Double(cols[3].trimmingCharacters(in: .whitespaces)) else { continue }

                entries.append(ParsedEntry(
                    date: dateStr,
                    calories: cals,
                    food: cols[2].trimmingCharacters(in: .whitespaces).isEmpty ? "Imported" : cols[2].trimmingCharacters(in: .whitespaces),
                    time: cols[1].trimmingCharacters(in: .whitespaces),
                    protein: cols.count > 4 ? Double(cols[4].trimmingCharacters(in: .whitespaces)) : nil,
                    carbs: cols.count > 5 ? Double(cols[5].trimmingCharacters(in: .whitespaces)) : nil,
                    fat: cols.count > 6 ? Double(cols[6].trimmingCharacters(in: .whitespaces)) : nil,
                    healthScore: nil
                ))
            }
        }

        if entries.isEmpty {
            parseError = "No valid rows found. Check your CSV — ensure date and calories columns exist."
            return
        }

        parsedEntries = entries
        step = .preview
    }

    private func safeCol(_ cols: [String], _ idx: Int?) -> String? {
        guard let i = idx, i < cols.count else { return nil }
        let val = cols[i].trimmingCharacters(in: .whitespaces)
        return val.isEmpty ? nil : val
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for ch in line {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == "," && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }
        result.append(current)
        return result
    }

    // MARK: - Import

    private func importEntries() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")

        importedCount = 0

        for parsed in parsedEntries {
            guard let date = formatter.date(from: parsed.date) else { continue }
            let now = Date()
            let entry = CalorieEntry(
                food: parsed.food,
                calories: parsed.calories,
                protein: parsed.protein,
                carbs: parsed.carbs,
                fat: parsed.fat,
                healthScore: parsed.healthScore,
                time: parsed.time.isEmpty ? DateHelpers.timeString(from: now) : parsed.time,
                date: DateHelpers.startOfDay(date),
                timestamp: now
            )
            modelContext.insert(entry)
            importedCount += 1
        }

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        step = .done
    }
}

// MARK: - Supporting Views

private struct MacroInput: View {
    let label: String
    @Binding var value: Double?

    var body: some View {
        HStack(spacing: 2) {
            Text(label)
                .font(.caption.bold())
                .foregroundStyle(labelColor)
                .frame(width: 14)
            TextField("—", text: Binding(
                get: { value.map { String(format: "%.0f", $0) } ?? "" },
                set: { value = Double($0) }
            ))
            .keyboardType(.decimalPad)
            .font(.subheadline)
            .frame(width: 36)
            .multilineTextAlignment(.trailing)
        }
    }

    private var labelColor: Color {
        switch label {
        case "P": return .blue
        case "C": return .green
        case "F": return .orange
        default: return .secondary
        }
    }
}

struct ParsedEntry: Identifiable {
    let id = UUID()
    var date: String
    var calories: Double
    var food: String
    var time: String
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var healthScore: Int?

    var parsedDate: Date? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: date)
    }

    var parsedTime: Date? {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.locale = Locale(identifier: "en_US_POSIX")
        if let t = f.date(from: time) {
            // Combine with the parsed date for a meaningful Date object
            let cal = Calendar.current
            let dateBase = parsedDate ?? Date()
            var comps = cal.dateComponents([.year, .month, .day], from: dateBase)
            let timeComps = cal.dateComponents([.hour, .minute], from: t)
            comps.hour = timeComps.hour
            comps.minute = timeComps.minute
            return cal.date(from: comps)
        }
        return nil
    }
}
