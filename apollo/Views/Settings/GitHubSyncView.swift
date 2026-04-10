import SwiftUI
import SwiftData

struct GitHubSyncView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("githubToken") private var token: String = ""
    @AppStorage("githubRepo") private var repo: String = ""
    @AppStorage("importConflictPolicy") private var conflictPolicy: String = "skipExisting"
    @AppStorage("exportPolicy") private var exportPolicy: String = "mergeWithGitHub"
    @Query(sort: \CalorieEntry.date) private var allEntries: [CalorieEntry]
    @Query(sort: \WeightEntry.date) private var allWeights: [WeightEntry]

    @State private var status: SyncStatus = .idle
    @State private var progressMessage = ""
    @State private var progressValue: Double = 0
    @State private var progressTotal: Double = 1
    @State private var connectionValid: Bool?
    @State private var importStartDate: Date = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
    @State private var importEndDate: Date = Date()
    @State private var importedCount = 0
    @State private var skippedCount = 0
    @State private var overwrittenCount = 0

    enum SyncStatus { case idle, testing, exporting, importing, success, error }

    enum ConflictPolicy: String, CaseIterable {
        case skipExisting = "skipExisting"
        case overwriteWithGitHub = "overwriteWithGitHub"
        case replaceDayWithGitHub = "replaceDayWithGitHub"

        var label: String {
            switch self {
            case .skipExisting: return "Skip Existing"
            case .overwriteWithGitHub: return "Overwrite with GitHub"
            case .replaceDayWithGitHub: return "Replace Entire Day"
            }
        }

        var description: String {
            switch self {
            case .skipExisting: return "Keep local entries, only add new ones from GitHub"
            case .overwriteWithGitHub: return "Update matching entries with GitHub data, add new ones"
            case .replaceDayWithGitHub: return "Delete all local entries for each day and use GitHub data instead"
            }
        }
    }

    private var currentPolicy: ConflictPolicy {
        ConflictPolicy(rawValue: conflictPolicy) ?? .skipExisting
    }

    enum ExportPolicy: String, CaseIterable {
        case mergeWithGitHub = "mergeWithGitHub"
        case replaceOnGitHub = "replaceOnGitHub"

        var label: String {
            switch self {
            case .mergeWithGitHub: return "Merge with GitHub"
            case .replaceOnGitHub: return "Replace on GitHub"
            }
        }

        var description: String {
            switch self {
            case .mergeWithGitHub: return "Merge local entries into existing GitHub files, keeping entries only in GitHub"
            case .replaceOnGitHub: return "Replace entire day files on GitHub with local data only"
            }
        }
    }

    private var currentExportPolicy: ExportPolicy {
        ExportPolicy(rawValue: exportPolicy) ?? .mergeWithGitHub
    }

    var body: some View {
        Form {
            Section("GitHub Connection") {
                SecureField("Personal Access Token", text: $token)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                TextField("Repository (owner/repo)", text: $repo)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Button {
                    Task { await testConnection() }
                } label: {
                    HStack {
                        Label("Test Connection", systemImage: "antenna.radiowaves.left.and.right")
                        Spacer()
                        if status == .testing {
                            ProgressView()
                        } else if let valid = connectionValid {
                            Image(systemName: valid ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(valid ? .green : .red)
                        }
                    }
                }
                .disabled(token.isEmpty || repo.isEmpty || status == .testing)
            }

            Section {
                Picker("On Conflict", selection: $conflictPolicy) {
                    ForEach(ConflictPolicy.allCases, id: \.rawValue) { policy in
                        Text(policy.label).tag(policy.rawValue)
                    }
                }
            } header: {
                Text("Import Conflict Policy")
            } footer: {
                Text(currentPolicy.description)
            }

            Section {
                Picker("Export Mode", selection: $exportPolicy) {
                    ForEach(ExportPolicy.allCases, id: \.rawValue) { policy in
                        Text(policy.label).tag(policy.rawValue)
                    }
                }
            } header: {
                Text("Export Policy")
            } footer: {
                Text(currentExportPolicy.description)
            }

            Section {
                Button {
                    Task { await exportToGitHub() }
                } label: {
                    HStack {
                        Spacer()
                        Label("Export to GitHub", systemImage: "arrow.up.to.line")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(token.isEmpty || repo.isEmpty || allEntries.isEmpty || status == .exporting)
                .buttonStyle(.glassProminent)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

                if status == .exporting {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: progressValue, total: progressTotal)
                        Text(progressMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Export")
            } footer: {
                Text("Pushes all local entries to your GitHub repo as data/YYYY-MM-DD.json files. Compatible with the Angular calorie tracker.")
            }

            Section {
                DatePicker("From", selection: $importStartDate, displayedComponents: .date)
                DatePicker("To", selection: $importEndDate, displayedComponents: .date)

                Button {
                    Task { await importFromGitHub() }
                } label: {
                    HStack {
                        Spacer()
                        Label("Import from GitHub", systemImage: "arrow.down.to.line")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(token.isEmpty || repo.isEmpty || status == .importing)
                .buttonStyle(.glass)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

                if status == .importing {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: progressValue, total: progressTotal)
                        Text(progressMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Import")
            } footer: {
                Text("Pulls entries from your GitHub repo for the selected date range. Duplicate handling is controlled by the conflict policy above.")
            }

            if status == .success {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Sync complete", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        if importedCount > 0 {
                            Text("Added: \(importedCount) entries")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if skippedCount > 0 {
                            Text("Skipped (already existed): \(skippedCount)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if overwrittenCount > 0 {
                            Text("Overwritten: \(overwrittenCount)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } else if status == .error {
                Section {
                    Label(progressMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("GitHub Sync")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - GitHub API

    private var baseURL: String { "https://api.github.com/repos/\(repo)" }

    private var headers: [String: String] {
        [
            "Authorization": "Bearer \(token)",
            "Accept": "application/vnd.github.v3+json",
            "Content-Type": "application/json",
        ]
    }

    private func testConnection() async {
        status = .testing
        connectionValid = nil
        do {
            var request = URLRequest(url: URL(string: baseURL)!)
            request.timeoutInterval = 15
            for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
            let (_, response) = try await URLSession.shared.data(for: request)
            connectionValid = (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            connectionValid = false
        }
        status = .idle
    }

    private func exportToGitHub() async {
        status = .exporting
        let grouped = Dictionary(grouping: allEntries) { DateHelpers.dateString(from: $0.date) }
        let weightsByDate = Dictionary(grouping: allWeights) { DateHelpers.dateString(from: $0.date) }
        let allDates = Set(grouped.keys).union(weightsByDate.keys).sorted()
        let policy = currentExportPolicy

        progressTotal = Double(allDates.count)
        progressValue = 0

        do {
            for dateStr in allDates {
                progressMessage = "Uploading \(dateStr)..."

                var jsonArray: [[String: Any]] = []

                // For merge policy, fetch existing GitHub data and keep entries not in local
                if policy == .mergeWithGitHub {
                    if let remoteEntries = try? await fetchFileContent(path: "data/\(dateStr).json") {
                        let localTimestamps = Set((grouped[dateStr] ?? []).compactMap {
                            ISO8601DateFormatter().string(from: $0.timestamp)
                        })
                        let localHasWeight = !(weightsByDate[dateStr] ?? []).isEmpty
                        for remote in remoteEntries {
                            let isMeta = (remote["_meta"] as? String) == "dailyWeight"
                            if isMeta && localHasWeight { continue }
                            if let ts = remote["timestamp"] as? String, localTimestamps.contains(ts) { continue }
                            jsonArray.append(remote)
                        }
                    }
                }

                for entry in (grouped[dateStr] ?? []) {
                    var dict: [String: Any] = [
                        "timestamp": ISO8601DateFormatter().string(from: entry.timestamp),
                        "date": dateStr,
                        "food": entry.food,
                        "calories": entry.calories,
                        "time": entry.time,
                    ]
                    if let p = entry.protein { dict["protein"] = p }
                    if let c = entry.carbs { dict["carbs"] = c }
                    if let f = entry.fat { dict["fat"] = f }
                    if let hs = entry.healthScore { dict["healthScore"] = hs }
                    jsonArray.append(dict)
                }

                for weight in (weightsByDate[dateStr] ?? []) {
                    jsonArray.append([
                        "_meta": "dailyWeight",
                        "weightKg": weight.weightKg,
                        "timestamp": ISO8601DateFormatter().string(from: weight.timestamp),
                        "date": dateStr,
                    ])
                }

                let jsonData = try JSONSerialization.data(withJSONObject: jsonArray, options: [.prettyPrinted, .sortedKeys])
                let base64Content = jsonData.base64EncodedString()
                let path = "data/\(dateStr).json"

                let sha = try? await getFileSHA(path: path)
                try await putFile(path: path, content: base64Content, sha: sha, message: "Add entry \(dateStr): \(ISO8601DateFormatter().string(from: Date()))")

                progressValue += 1
            }

            status = .success
            importedCount = 0
            skippedCount = 0
            overwrittenCount = 0
            progressMessage = "Exported \(allDates.count) day files"
        } catch {
            status = .error
            progressMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func importFromGitHub() async {
        status = .importing
        importedCount = 0
        skippedCount = 0
        overwrittenCount = 0

        let cal = Calendar.current
        let start = DateHelpers.startOfDay(importStartDate)
        let end = DateHelpers.startOfDay(importEndDate)
        let dayCount = max(1, DateHelpers.daysBetween(start, end) + 1)
        let policy = currentPolicy

        progressTotal = Double(dayCount)
        progressValue = 0

        do {
            for dayOffset in 0..<dayCount {
                guard let date = cal.date(byAdding: .day, value: dayOffset, to: start) else { continue }
                let dateStr = DateHelpers.dateString(from: date)
                progressMessage = "Fetching \(dateStr)..."
                let dayStart = DateHelpers.startOfDay(date)

                if let jsonArray = try await fetchFileContent(path: "data/\(dateStr).json") {

                    // For "replace entire day" policy, delete all local entries for this day first
                    if policy == .replaceDayWithGitHub {
                        let localForDay = allEntries.filter { DateHelpers.isSameDay($0.date, dayStart) }
                        let weightsForDay = allWeights.filter { DateHelpers.isSameDay($0.date, dayStart) }
                        for entry in localForDay { modelContext.delete(entry) }
                        for weight in weightsForDay { modelContext.delete(weight) }
                        if !localForDay.isEmpty || !weightsForDay.isEmpty {
                            overwrittenCount += localForDay.count + weightsForDay.count
                        }
                    }

                    // Build a set of existing timestamps for this day for dedup
                    let existingTimestamps: Set<Double> = {
                        if policy == .replaceDayWithGitHub { return [] } // already cleared
                        return Set(allEntries
                            .filter { DateHelpers.isSameDay($0.date, dayStart) }
                            .map { $0.timestamp.timeIntervalSince1970 })
                    }()

                    let existingWeightDates: Set<String> = {
                        if policy == .replaceDayWithGitHub { return [] }
                        return Set(allWeights
                            .filter { DateHelpers.isSameDay($0.date, dayStart) }
                            .map { DateHelpers.dateString(from: $0.date) })
                    }()

                    for item in jsonArray {
                        if let meta = item["_meta"] as? String, meta == "dailyWeight" {
                            if let kg = item["weightKg"] as? Double {
                                if existingWeightDates.contains(dateStr) {
                                    if policy == .overwriteWithGitHub {
                                        if let existing = allWeights.first(where: { DateHelpers.isSameDay($0.date, dayStart) }) {
                                            existing.weightKg = kg
                                            overwrittenCount += 1
                                        }
                                    } else {
                                        skippedCount += 1
                                    }
                                } else {
                                    let ts = parseTimestamp(item["timestamp"] as? String) ?? date
                                    let weightEntry = WeightEntry(weightKg: kg, date: dayStart, timestamp: ts)
                                    modelContext.insert(weightEntry)
                                    importedCount += 1
                                }
                            }
                        } else if let food = item["food"] as? String,
                                  let calories = parseCalories(item["calories"]) {
                            let ts = parseTimestamp(item["timestamp"] as? String) ?? date
                            let tsKey = ts.timeIntervalSince1970

                            if existingTimestamps.contains(tsKey) {
                                if policy == .overwriteWithGitHub {
                                    // Find and update the existing entry
                                    if let existing = allEntries.first(where: {
                                        abs($0.timestamp.timeIntervalSince1970 - tsKey) < 0.001
                                    }) {
                                        existing.food = food
                                        existing.calories = calories
                                        existing.protein = item["protein"] as? Double
                                        existing.carbs = item["carbs"] as? Double
                                        existing.fat = item["fat"] as? Double
                                        existing.healthScore = parseIntValue(item["healthScore"])
                                        existing.time = (item["time"] as? String) ?? existing.time
                                        overwrittenCount += 1
                                    }
                                } else {
                                    skippedCount += 1
                                }
                            } else {
                                let entry = CalorieEntry(
                                    food: food,
                                    calories: calories,
                                    protein: item["protein"] as? Double,
                                    carbs: item["carbs"] as? Double,
                                    fat: item["fat"] as? Double,
                                    healthScore: parseIntValue(item["healthScore"]),
                                    time: (item["time"] as? String) ?? DateHelpers.timeString(from: ts),
                                    date: dayStart,
                                    timestamp: ts
                                )
                                modelContext.insert(entry)
                                importedCount += 1
                            }
                        }
                    }
                }
                progressValue += 1
            }
            try modelContext.save()
            status = .success
            progressMessage = "Import complete"
        } catch {
            status = .error
            progressMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Helpers

    private func parseCalories(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let s = value as? String { return Double(s) }
        return nil
    }

    private func parseIntValue(_ value: Any?) -> Int? {
        if let i = value as? Int { return i }
        if let d = value as? Double { return Int(d) }
        return nil
    }

    private func getFileSHA(path: String) async throws -> String {
        let url = URL(string: "\(baseURL)/contents/\(path)")!
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let sha = json?["sha"] as? String else { throw URLError(.cannotParseResponse) }
        return sha
    }

    private func putFile(path: String, content: String, sha: String?, message: String) async throws {
        let url = URL(string: "\(baseURL)/contents/\(path)")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.timeoutInterval = 15
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }

        var body: [String: Any] = [
            "message": message,
            "content": content,
        ]
        if let sha { body["sha"] = sha }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (_, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0

        if statusCode == 409 {
            let freshSHA = try await getFileSHA(path: path)
            body["sha"] = freshSHA
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (_, retryResponse) = try await URLSession.shared.data(for: request)
            guard let retryCode = (retryResponse as? HTTPURLResponse)?.statusCode, (200...299).contains(retryCode) else {
                throw URLError(.badServerResponse)
            }
            return
        }

        guard (200...299).contains(statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    private func fetchFileContent(path: String) async throws -> [[String: Any]]? {
        let url = URL(string: "\(baseURL)/contents/\(path)")!
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let contentStr = json?["content"] as? String else { return nil }
        let cleanBase64 = contentStr.replacingOccurrences(of: "\n", with: "")
        guard let decoded = Data(base64Encoded: cleanBase64) else { return nil }
        return try JSONSerialization.jsonObject(with: decoded) as? [[String: Any]]
    }

    private func parseTimestamp(_ str: String?) -> Date? {
        guard let str else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: str) ?? ISO8601DateFormatter().date(from: str)
    }
}

#Preview {
    NavigationStack {
        GitHubSyncView()
    }
    .modelContainer(for: [CalorieEntry.self, WeightEntry.self], inMemory: true)
}
