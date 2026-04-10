//
//  ApolloWidgets.swift
//  ApolloWidgets
//
//  Created by Harsha T M on 08/04/26.
//

import WidgetKit
import SwiftUI

// MARK: - Timeline Provider

struct ApolloProvider: TimelineProvider {
    func placeholder(in context: Context) -> ApolloEntry {
        ApolloEntry.placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (ApolloEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ApolloEntry>) -> Void) {
        let entry = currentEntry()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func currentEntry() -> ApolloEntry {
        guard let data = WidgetDataStore.load() else { return .placeholder }
        return ApolloEntry(
            date: Date(),
            todayCalories: data.todayCalories,
            dailyBudget: data.dailyBudget,
            entryCount: data.todayEntryCount,
            currentStreak: data.currentStreak,
            longestStreak: data.longestStreak,
            weeklyCalories: data.weeklyCalories.map {
                ApolloEntry.DayData(label: $0.label, calories: $0.calories)
            }
        )
    }
}

// MARK: - Timeline Entry

struct ApolloEntry: TimelineEntry {
    let date: Date
    let todayCalories: Double
    let dailyBudget: Int
    let entryCount: Int
    let currentStreak: Int
    let longestStreak: Int
    let weeklyCalories: [DayData]

    struct DayData {
        let label: String
        let calories: Double
    }

    var progress: Double {
        dailyBudget > 0 ? min(todayCalories / Double(dailyBudget), 1.5) : 0
    }

    var remaining: Int {
        max(0, dailyBudget - Int(todayCalories))
    }

    static let placeholder = ApolloEntry(
        date: Date(),
        todayCalories: 1450,
        dailyBudget: 2000,
        entryCount: 5,
        currentStreak: 7,
        longestStreak: 14,
        weeklyCalories: [
            DayData(label: "Mon", calories: 1800),
            DayData(label: "Tue", calories: 2100),
            DayData(label: "Wed", calories: 1950),
            DayData(label: "Thu", calories: 1700),
            DayData(label: "Fri", calories: 2200),
            DayData(label: "Sat", calories: 1600),
            DayData(label: "Sun", calories: 1450),
        ]
    )
}

// MARK: - Daily Progress Widget (Small)

struct DailyProgressWidget: Widget {
    let kind = "DailyProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ApolloProvider()) { entry in
            DailyProgressView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Daily Progress")
        .description("Track calories toward your daily budget.")
        .supportedFamilies([.systemSmall])
    }
}

struct DailyProgressView: View {
    let entry: ApolloEntry

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(.quaternary, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: min(entry.progress, 1.0))
                    .stroke(
                        entry.todayCalories > Double(entry.dailyBudget) ? .red : .orange,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 0) {
                    Text("\(Int(entry.todayCalories))")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .minimumScaleFactor(0.6)
                    Text("/ \(entry.dailyBudget)")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 80, height: 80)

            if entry.remaining > 0 {
                Text("\(entry.remaining) left")
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                Text("Over budget")
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(.red)
            }
        }
    }
}

// MARK: - Streak Widget (Small)

struct StreakWidget: Widget {
    let kind = "StreakWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ApolloProvider()) { entry in
            StreakWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Streak")
        .description("Your current logging streak.")
        .supportedFamilies([.systemSmall])
    }
}

struct StreakWidgetView: View {
    let entry: ApolloEntry

    var body: some View {
        VStack(spacing: 8) {
            Text("🔥")
                .font(.system(size: 40))

            Text("\(entry.currentStreak)")
                .font(.system(size: 36, weight: .bold, design: .rounded))

            Text("day streak")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)

            if entry.longestStreak > entry.currentStreak {
                Text("Best: \(entry.longestStreak)")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - Weekly Overview Widget (Medium)

struct WeeklyOverviewWidget: Widget {
    let kind = "WeeklyOverviewWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ApolloProvider()) { entry in
            WeeklyOverviewView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Weekly Overview")
        .description("Your calorie intake for the past 7 days.")
        .supportedFamilies([.systemMedium])
    }
}

struct WeeklyOverviewView: View {
    let entry: ApolloEntry

    private var maxCal: Double {
        max(entry.weeklyCalories.map(\.calories).max() ?? 1, Double(entry.dailyBudget))
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(.orange)
                    Text("\(entry.currentStreak)d")
                        .font(.system(.caption, design: .rounded, weight: .bold))
                }

                Text("\(Int(entry.todayCalories))")
                    .font(.system(.title, design: .rounded, weight: .bold))
                Text("of \(entry.dailyBudget)")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(entry.entryCount) meals")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 80)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(entry.weeklyCalories, id: \.label) { day in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(day.calories > Double(entry.dailyBudget) ? AnyShapeStyle(.red.opacity(0.8)) : AnyShapeStyle(.orange.gradient))
                            .frame(height: max(4, CGFloat(day.calories / maxCal) * 80))

                        Text(day.label)
                            .font(.system(size: 9, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

// MARK: - Quick Stats Widget (Small + Accessory)

struct QuickStatsWidget: Widget {
    let kind = "QuickStatsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ApolloProvider()) { entry in
            QuickStatsView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Quick Stats")
        .description("Today's calories and streak at a glance.")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}

struct QuickStatsView: View {
    @Environment(\.widgetFamily) var family
    let entry: ApolloEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Image(systemName: "flame.fill")
                    Text("\(entry.currentStreak)d streak")
                        .font(.headline)
                }
                Text("\(Int(entry.todayCalories)) / \(entry.dailyBudget) kcal")
                    .font(.caption)
                Text("\(entry.entryCount) entries today")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        default:
            VStack(spacing: 6) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Today")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.secondary)
                        Text("\(Int(entry.todayCalories))")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                        Text("kcal")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("🔥")
                            .font(.title3)
                        Text("\(entry.currentStreak)")
                            .font(.system(.title3, design: .rounded, weight: .bold))
                        Text("streak")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.quaternary)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(entry.todayCalories > Double(entry.dailyBudget) ? .red : .orange)
                            .frame(width: geo.size.width * min(entry.progress, 1.0))
                    }
                }
                .frame(height: 8)
            }
        }
    }
}

// MARK: - Previews

#Preview("Daily Progress", as: .systemSmall) {
    DailyProgressWidget()
} timeline: {
    ApolloEntry.placeholder
}

#Preview("Streak", as: .systemSmall) {
    StreakWidget()
} timeline: {
    ApolloEntry.placeholder
}

#Preview("Weekly", as: .systemMedium) {
    WeeklyOverviewWidget()
} timeline: {
    ApolloEntry.placeholder
}

#Preview("Quick Stats", as: .systemSmall) {
    QuickStatsWidget()
} timeline: {
    ApolloEntry.placeholder
}
