import SwiftUI
import SwiftData

// ContentView is replaced by MainTabView as the root view.
// This file is kept for backward compatibility with previews.
struct ContentView: View {
    var body: some View {
        MainTabView()
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [CalorieEntry.self, WeightEntry.self], inMemory: true)
}
