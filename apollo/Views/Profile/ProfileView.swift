import SwiftUI
import SwiftData

struct ProfileView: View {
    @Query(sort: \CalorieEntry.date) private var allEntries: [CalorieEntry]
    @AppStorage("dailyCalorieBudget") private var dailyBudget: Int = 2000

    @State private var showingSettings = false

    private var activeDates: Set<String> {
        Set(allEntries.map { DateHelpers.dateString(from: $0.date) })
    }

    private var currentStreak: Int {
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

    private var todayCalories: Int {
        Int(allEntries
            .filter { DateHelpers.isSameDay($0.date, Date()) }
            .reduce(0) { $0 + $1.calories })
    }

    var body: some View {
        List {
            // Profile header
            Section {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(.orange.gradient)
                            .frame(width: 80, height: 80)
                        Image(systemName: "flame.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.white)
                    }

                    Text("Apollo")
                        .font(.title2.bold())

                    HStack(spacing: 24) {
                        VStack(spacing: 2) {
                            Text("\(currentStreak)")
                                .font(.title3.bold())
                            Text("day streak")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Divider().frame(height: 30)
                        VStack(spacing: 2) {
                            Text("\(todayCalories)")
                                .font(.title3.bold())
                            Text("kcal today")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Divider().frame(height: 30)
                        VStack(spacing: 2) {
                            Text("\(activeDates.count)")
                                .font(.title3.bold())
                            Text("total days")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }

            Section("Tracking") {
                NavigationLink {
                    StreaksView()
                } label: {
                    Label {
                        HStack {
                            Text("Streaks")
                            Spacer()
                            if currentStreak > 0 {
                                Text("🔥 \(currentStreak)")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.orange)
                            }
                        }
                    } icon: {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(.orange)
                    }
                }

                NavigationLink {
                    ReportGeneratorView()
                } label: {
                    Label {
                        Text("Report Generator")
                    } icon: {
                        Image(systemName: "doc.text.magnifyingglass")
                            .foregroundStyle(.blue)
                    }
                }
            }

            Section("Settings") {
                NavigationLink {
                    SettingsView()
                } label: {
                    Label {
                        Text("Settings")
                    } icon: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.gray)
                    }
                }
            }
        }
        .navigationTitle("Profile")
    }
}

#Preview {
    NavigationStack {
        ProfileView()
    }
    .modelContainer(for: [CalorieEntry.self, WeightEntry.self, Recipe.self, RecipeIngredient.self], inMemory: true)
}
