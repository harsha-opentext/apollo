import SwiftUI
import SwiftData

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CalorieEntry.timestamp, order: .reverse) private var allEntries: [CalorieEntry]
    @Query(sort: \WeightEntry.date, order: .reverse) private var allWeights: [WeightEntry]

    @State private var filterPreset: FilterPreset = .last7Days
    @State private var searchText = ""
    @State private var customStart: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    @State private var customEnd: Date = Date()
    @State private var showWeightChart = false
    @State private var editingEntry: CalorieEntry?
    @State private var repeatEntry: CalorieEntry?

    enum FilterPreset: String, CaseIterable {
        case today = "Today"
        case yesterday = "Yesterday"
        case last7Days = "Last 7 Days"
        case last14Days = "Last 14 Days"
        case last30Days = "Last 30 Days"
        case last90Days = "Last 90 Days"
        case allTime = "All Time"
        case custom = "Custom"
    }

    private var dateRange: (start: Date, end: Date) {
        let today = DateHelpers.startOfDay()
        switch filterPreset {
        case .today: return (today, today.addingTimeInterval(86400))
        case .yesterday:
            let y = DateHelpers.daysAgo(1)
            return (y, today)
        case .last7Days: return (DateHelpers.daysAgo(7), today.addingTimeInterval(86400))
        case .last14Days: return (DateHelpers.daysAgo(14), today.addingTimeInterval(86400))
        case .last30Days: return (DateHelpers.daysAgo(30), today.addingTimeInterval(86400))
        case .last90Days: return (DateHelpers.daysAgo(90), today.addingTimeInterval(86400))
        case .allTime: return (.distantPast, .distantFuture)
        case .custom: return (DateHelpers.startOfDay(customStart), DateHelpers.startOfDay(customEnd).addingTimeInterval(86400))
        }
    }

    private var filteredEntries: [CalorieEntry] {
        let range = dateRange
        return allEntries.filter { entry in
            entry.date >= range.start && entry.date < range.end &&
            (searchText.isEmpty || entry.food.localizedCaseInsensitiveContains(searchText))
        }
    }

    private var groupedByDate: [(date: Date, entries: [CalorieEntry])] {
        let grouped = Dictionary(grouping: filteredEntries) { DateHelpers.startOfDay($0.date) }
        return grouped.sorted { $0.key > $1.key }.map { (date: $0.key, entries: $0.value) }
    }

    private func weight(for date: Date) -> WeightEntry? {
        allWeights.first { DateHelpers.isSameDay($0.date, date) }
    }

    var body: some View {
        List {
            HistoryStatsBar(entries: filteredEntries)

            Section {
                Picker("Period", selection: $filterPreset) {
                    ForEach(FilterPreset.allCases, id: \.self) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }

                if filterPreset == .custom {
                    DatePicker("From", selection: $customStart, displayedComponents: .date)
                    DatePicker("To", selection: $customEnd, displayedComponents: .date)
                }
            }

            if filteredEntries.isEmpty {
                ContentUnavailableView.search(text: searchText.isEmpty ? "this period" : searchText)
            } else {
                ForEach(groupedByDate, id: \.date) { group in
                    Section {
                        ForEach(group.entries) { entry in
                            EntryRowView(entry: entry)
                                .contentShape(Rectangle())
                                .onTapGesture { editingEntry = entry }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        withAnimation { modelContext.delete(entry) }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        repeatEntry = entry
                                    } label: {
                                        Label("Add to Today", systemImage: "arrow.uturn.forward")
                                    }
                                    .tint(.blue)
                                }
                        }
                    } header: {
                        HStack {
                            Text(DateHelpers.readableDate(group.date))
                            Text("(\(group.entries.count))")
                                .foregroundStyle(.secondary)
                            if let w = weight(for: group.date) {
                                Spacer()
                                Label("\(w.weightKg, specifier: "%.1f") kg", systemImage: "scalemass.fill")
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("History")
        .searchable(text: $searchText, prompt: "Search foods")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showWeightChart = true
                } label: {
                    Image(systemName: "chart.xyaxis.line")
                }
                .disabled(allWeights.count < 2)
            }
        }
        .sheet(isPresented: $showWeightChart) {
            NavigationStack {
                WeightChartView(weights: Array(allWeights.prefix(90)))
                    .navigationTitle("Weight Trend")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showWeightChart = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $editingEntry) { entry in
            NavigationStack {
                EditEntryView(entry: entry)
            }
        }
        .sheet(item: $repeatEntry) { source in
            NavigationStack {
                RepeatEntryView(source: source)
            }
        }
    }
}

#Preview {
    NavigationStack {
        HistoryView()
    }
    .modelContainer(for: [CalorieEntry.self, WeightEntry.self], inMemory: true)
}
