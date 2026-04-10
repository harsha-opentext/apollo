import SwiftUI
import SwiftData

struct TrackerView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("dailyCalorieBudget") private var dailyBudget: Int = 2000

    @Query(sort: \CalorieEntry.timestamp, order: .reverse)
    private var allEntries: [CalorieEntry]

    @State private var selectedTab = 0
    @State private var editingEntry: CalorieEntry?
    @State private var repeatEntry: CalorieEntry?

    private var todayEntries: [CalorieEntry] {
        allEntries.filter { DateHelpers.isSameDay($0.date, Date()) }
    }

    private var todayCalories: Int {
        Int(todayEntries.reduce(0) { $0 + $1.calories })
    }

    var body: some View {
        List {
            Section {
                Picker("", selection: $selectedTab) {
                    Text("Add Entry").tag(0)
                    Text("Weight").tag(1)
                    Text("CSV Import").tag(2)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .padding(.horizontal)
            }

            if selectedTab == 0 {
                EntryFormView()
            } else if selectedTab == 1 {
                WeightFormView()
            }

            Section {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Today's Entries")
                            .font(.headline)
                        Text("\(todayEntries.count) entries")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("\(todayCalories)")
                            .font(.title2.bold())
                            .foregroundStyle(todayCalories > dailyBudget ? .red : .primary)
                        Text("/ \(dailyBudget) kcal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                if todayEntries.isEmpty {
                    ContentUnavailableView(
                        "No entries yet",
                        systemImage: "fork.knife",
                        description: Text("Add your first meal to start tracking")
                    )
                } else {
                    ForEach(todayEntries) { entry in
                        EntryRowView(entry: entry)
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
                                    Label("Repeat", systemImage: "doc.on.doc")
                                }
                                .tint(.blue)
                            }
                            .onTapGesture {
                                editingEntry = entry
                            }
                    }
                }
            }
        }
        .navigationTitle("Log")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { selectedTab == 2 },
            set: { if !$0 { selectedTab = 0 } }
        )) {
            NavigationStack {
                CSVImportView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { selectedTab = 0 }
                        }
                    }
            }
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

    private func duplicateEntry(_ entry: CalorieEntry) {
        let now = Date()
        let newEntry = CalorieEntry(
            food: entry.food,
            calories: entry.calories,
            protein: entry.protein,
            carbs: entry.carbs,
            fat: entry.fat,
            healthScore: entry.healthScore,
            time: DateHelpers.timeString(from: now),
            date: DateHelpers.startOfDay(now),
            timestamp: now
        )
        modelContext.insert(newEntry)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

#Preview {
    NavigationStack {
        TrackerView()
    }
    .modelContainer(for: [CalorieEntry.self, WeightEntry.self], inMemory: true)
}
