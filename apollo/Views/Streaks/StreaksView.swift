import SwiftUI
import SwiftData

struct StreaksView: View {
    @Query(sort: \CalorieEntry.date) private var allEntries: [CalorieEntry]
    @State private var displayedMonth: Date = DateHelpers.startOfDay()

    private var activeDates: Set<String> {
        Set(allEntries.map { DateHelpers.dateString(from: $0.date) })
    }

    private var currentStreak: Int {
        computeStreak(from: Date())
    }

    private var longestStreak: Int {
        guard !activeDates.isEmpty else { return 0 }
        let sorted = activeDates.sorted()
        var longest = 0
        var current = 1
        for i in 1..<sorted.count {
            if let prev = DateHelpers.date(from: sorted[i - 1]),
               let cur = DateHelpers.date(from: sorted[i]),
               DateHelpers.daysBetween(prev, cur) == 1 {
                current += 1
            } else {
                longest = max(longest, current)
                current = 1
            }
        }
        return max(longest, current)
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 24) {
                    Spacer()
                    VStack(spacing: 4) {
                        Text("🔥")
                            .font(.system(size: 40))
                        Text("\(currentStreak)")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                        Text("day streak")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    VStack(spacing: 4) {
                        Text("🏆")
                            .font(.system(size: 40))
                        Text("\(longestStreak)")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                        Text("longest streak")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }

            Section {
                MonthCalendarView(month: displayedMonth, activeDates: activeDates)
            } header: {
                HStack {
                    Button {
                        moveMonth(-1)
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    Spacer()
                    Text(monthYearString(displayedMonth))
                        .font(.headline)
                    Spacer()
                    Button {
                        moveMonth(1)
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(isCurrentMonth)
                }
                .padding(.vertical, 4)
            }

            if let lastActive = activeDates.sorted().last {
                Section("Details") {
                    HStack {
                        Text("Last active")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(lastActive)
                    }
                    HStack {
                        Text("Total active days")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(activeDates.count)")
                    }
                }
            }
        }
        .navigationTitle("Streaks")
    }

    private func computeStreak(from date: Date) -> Int {
        var streak = 0
        var checkDate = DateHelpers.startOfDay(date)
        // Check if today has an entry; if not, start from yesterday
        if !activeDates.contains(DateHelpers.dateString(from: checkDate)) {
            checkDate = checkDate.addingTimeInterval(-86400)
        }
        while activeDates.contains(DateHelpers.dateString(from: checkDate)) {
            streak += 1
            checkDate = checkDate.addingTimeInterval(-86400)
        }
        return streak
    }

    private var isCurrentMonth: Bool {
        let cal = Calendar.current
        return cal.isDate(displayedMonth, equalTo: Date(), toGranularity: .month)
    }

    private func moveMonth(_ delta: Int) {
        if let newDate = Calendar.current.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = newDate
        }
    }

    private func monthYearString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f.string(from: date)
    }
}

#Preview {
    NavigationStack {
        StreaksView()
    }
    .modelContainer(for: CalorieEntry.self, inMemory: true)
}
