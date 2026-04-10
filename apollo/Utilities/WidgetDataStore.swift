import Foundation
import SwiftData

/// Shared data store for widget communication via UserDefaults.
/// The app writes to this after any data change, and widgets read from it.
/// NOTE: To enable widget sharing, create an App Group in Xcode
/// (e.g., "group.com.apollo.shared") and set it in both the app and widget targets.
/// For now, uses standard UserDefaults which works for in-app widget previews.
enum WidgetDataStore {
    static let suiteName = "group.com.apollo.shared"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    struct WidgetData: Codable {
        let todayCalories: Double
        let dailyBudget: Int
        let todayEntryCount: Int
        let currentStreak: Int
        let longestStreak: Int
        let weeklyCalories: [DayData]
        let lastUpdated: Date

        struct DayData: Codable {
            let date: String
            let calories: Double
            let label: String // "Mon", "Tue", etc.
        }
    }

    static func save(_ data: WidgetData) {
        guard let encoded = try? JSONEncoder().encode(data) else { return }
        defaults.set(encoded, forKey: "widgetData")
    }

    static func load() -> WidgetData? {
        guard let data = defaults.data(forKey: "widgetData") else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: data)
    }

    /// Call this from the app whenever entries change
    static func refresh(entries: [CalorieEntry], budget: Int) {
        let today = DateHelpers.startOfDay()
        let todayEntries = entries.filter { DateHelpers.isSameDay($0.date, today) }
        let todayCals = todayEntries.reduce(0.0) { $0 + $1.calories }

        // Streak
        let activeDates = Set(entries.map { DateHelpers.dateString(from: $0.date) })
        let streak = computeStreak(activeDates: activeDates)
        let longest = computeLongestStreak(activeDates: activeDates)

        // Weekly
        let cal = Calendar.current
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEE"

        var weekly: [WidgetData.DayData] = []
        for i in (0..<7).reversed() {
            guard let date = cal.date(byAdding: .day, value: -i, to: today) else { continue }
            let dateStr = DateHelpers.dateString(from: date)
            let dayCals = entries.filter { DateHelpers.isSameDay($0.date, date) }.reduce(0.0) { $0 + $1.calories }
            weekly.append(WidgetData.DayData(
                date: dateStr,
                calories: dayCals,
                label: dayFormatter.string(from: date)
            ))
        }

        let data = WidgetData(
            todayCalories: todayCals,
            dailyBudget: budget,
            todayEntryCount: todayEntries.count,
            currentStreak: streak,
            longestStreak: longest,
            weeklyCalories: weekly,
            lastUpdated: Date()
        )
        save(data)
    }

    private static func computeStreak(activeDates: Set<String>) -> Int {
        var streak = 0
        var checkDate = DateHelpers.startOfDay()
        if !activeDates.contains(DateHelpers.dateString(from: checkDate)) {
            checkDate = checkDate.addingTimeInterval(-86400)
        }
        while activeDates.contains(DateHelpers.dateString(from: checkDate)) {
            streak += 1
            checkDate = checkDate.addingTimeInterval(-86400)
        }
        return streak
    }

    private static func computeLongestStreak(activeDates: Set<String>) -> Int {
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
}
