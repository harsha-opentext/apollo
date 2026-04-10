import SwiftUI

struct SettingsView: View {
    @AppStorage("dailyCalorieBudget") private var dailyBudget: Int = 2000
    @AppStorage("colorSchemePreference") private var colorScheme: String = "system"
    @AppStorage("githubToken") private var githubToken: String = ""
    @AppStorage("githubRepo") private var githubRepo: String = ""

    @FocusState private var budgetFocused: Bool

    var body: some View {
        Form {
            Section("Daily Calorie Budget") {
                HStack {
                    TextField("Budget", value: $dailyBudget, format: .number)
                        .keyboardType(.numberPad)
                        .focused($budgetFocused)
                    Text("kcal/day")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Appearance") {
                Picker("Theme", selection: $colorScheme) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
            }

            Section("GitHub Sync") {
                NavigationLink {
                    GitHubSyncView()
                } label: {
                    HStack {
                        Label("GitHub Sync", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if !githubToken.isEmpty && !githubRepo.isEmpty {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
            }

            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.0.0")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { budgetFocused = false }
            }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
