import SwiftUI
import SwiftData

struct MainTabView: View {
    @AppStorage("colorSchemePreference") private var colorScheme: String = "system"
    @State private var showProfile = false

    var body: some View {
        TabView {
            Tab("Log", systemImage: "plus.circle.fill") {
                NavigationStack {
                    TrackerView()
                        .toolbar { profileButton }
                }
            }

            Tab("History", systemImage: "clock.arrow.circlepath") {
                NavigationStack {
                    HistoryView()
                        .toolbar { profileButton }
                }
            }

            Tab("Analytics", systemImage: "chart.pie.fill") {
                NavigationStack {
                    AnalyticsView()
                        .toolbar { profileButton }
                }
            }

            Tab("Recipes", systemImage: "book.closed.fill") {
                NavigationStack {
                    RecipesView()
                        .toolbar { profileButton }
                }
            }

            Tab("Cook", systemImage: "play.circle.fill") {
                NavigationStack {
                    PlaybookView()
                        .toolbar { profileButton }
                }
            }
        }
        .preferredColorScheme(resolvedColorScheme)
        .sheet(isPresented: $showProfile) {
            NavigationStack {
                ProfileView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showProfile = false }
                        }
                    }
            }
        }
    }

    private var profileButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showProfile = true
            } label: {
                ZStack {
                    Circle()
                        .fill(.orange.gradient)
                        .frame(width: 30, height: 30)
                    Image(systemName: "flame.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
    }

    private var resolvedColorScheme: ColorScheme? {
        switch colorScheme {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [CalorieEntry.self, WeightEntry.self], inMemory: true)
}
