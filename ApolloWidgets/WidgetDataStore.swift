import Foundation

/// Standalone copy of WidgetDataStore for the widget extension.
/// Reads data saved by the main app via shared UserDefaults.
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
            let label: String
        }
    }

    static func load() -> WidgetData? {
        guard let data = defaults.data(forKey: "widgetData") else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: data)
    }
}
