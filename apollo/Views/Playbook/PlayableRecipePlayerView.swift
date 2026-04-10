import SwiftUI
import SwiftData
import AudioToolbox
import Combine

// MARK: - Player View

struct PlayableRecipePlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let recipe: PlayableRecipe

    // stepID → remaining seconds
    @State private var activeTimers: [UUID: Int] = [:]
    // stepIDs whose timers have completed
    @State private var completedTimers: Set<UUID> = []
    // stepIDs that have been manually marked done
    @State private var completedSteps: Set<UUID> = []

    @State private var showLogSheet = false
    @State private var timerAlert: TimerAlert? = nil

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(Array(recipe.sortedSteps.enumerated()), id: \.element.id) { idx, step in
                        StepPlayerCard(
                            step: step,
                            stepNumber: idx + 1,
                            remainingSeconds: activeTimers[step.id],
                            isTimerDone: completedTimers.contains(step.id),
                            isStepDone: completedSteps.contains(step.id),
                            onStartTimer: { startTimer(for: step) },
                            onCancelTimer: { cancelTimer(for: step) },
                            onToggleDone: { toggleStepDone(step) }
                        )
                    }
                }
                .padding()
                .padding(.bottom, 80)
            }
            .navigationTitle(recipe.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    recipe.lastUsedDate = Date()
                    if recipe.totalCalories > 0 {
                        showLogSheet = true
                    } else {
                        dismiss()
                    }
                } label: {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Finish Cooking")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.green.gradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }
            }
        }
        .onReceive(ticker) { _ in
            tickAllTimers()
        }
        .sheet(isPresented: $showLogSheet) {
            LogPlayableRecipeView(recipe: recipe) {
                dismiss()
            }
        }
        .alert(item: $timerAlert) { alert in
            Alert(
                title: Text("Timer Done!"),
                message: Text("\"\(alert.stepTitle)\" timer finished."),
                dismissButton: .default(Text("OK"))
            )
        }
    }

    // MARK: - Timer logic

    private func startTimer(for step: PlayableStep) {
        guard step.timerSeconds > 0 else { return }
        activeTimers[step.id] = step.timerSeconds
        completedTimers.remove(step.id)
    }

    private func cancelTimer(for step: PlayableStep) {
        activeTimers.removeValue(forKey: step.id)
    }

    private func tickAllTimers() {
        var toRemove: [UUID] = []
        for (stepID, remaining) in activeTimers {
            let newValue = remaining - 1
            if newValue <= 0 {
                toRemove.append(stepID)
            } else {
                activeTimers[stepID] = newValue
            }
        }
        for stepID in toRemove {
            activeTimers.removeValue(forKey: stepID)
            completedTimers.insert(stepID)
            AudioServicesPlaySystemSound(1005)  // system ding
            // Show alert using step title
            if let step = recipe.sortedSteps.first(where: { $0.id == stepID }) {
                timerAlert = TimerAlert(stepTitle: step.title)
            }
        }
    }

    private func toggleStepDone(_ step: PlayableStep) {
        if completedSteps.contains(step.id) {
            completedSteps.remove(step.id)
        } else {
            completedSteps.insert(step.id)
        }
    }
}

// MARK: - Alert model

private struct TimerAlert: Identifiable {
    let id = UUID()
    let stepTitle: String
}

// MARK: - Step player card

private struct StepPlayerCard: View {
    let step: PlayableStep
    let stepNumber: Int
    let remainingSeconds: Int?          // nil = not started
    let isTimerDone: Bool
    let isStepDone: Bool
    let onStartTimer: () -> Void
    let onCancelTimer: () -> Void
    let onToggleDone: () -> Void

    private var isTimerRunning: Bool { remainingSeconds != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header row
            HStack(spacing: 10) {
                // Step number / done badge
                ZStack {
                    Circle()
                        .fill(isStepDone ? Color.green.gradient : Color.orange.gradient)
                        .frame(width: 30, height: 30)
                    if isStepDone {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(stepNumber)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }

                Text(step.title)
                    .font(.headline)
                    .strikethrough(isStepDone)
                    .foregroundStyle(isStepDone ? .secondary : .primary)

                Spacer()

                // Mark done toggle
                Button(action: onToggleDone) {
                    Image(systemName: isStepDone ? "arrow.uturn.backward.circle" : "checkmark.circle")
                        .font(.title3)
                        .foregroundStyle(isStepDone ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color.green))
                }
                .buttonStyle(.plain)
            }

            // Description
            if !step.stepDescription.isEmpty {
                Text(step.stepDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            // Timer controls
            if step.hasTimer {
                Divider()
                HStack(spacing: 12) {
                    if isTimerDone {
                        // Done state
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text("Timer done!")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.green)
                        }
                        Spacer()
                        Button("Restart") { onStartTimer() }
                            .font(.caption)
                            .foregroundStyle(.blue)
                    } else if isTimerRunning, let remaining = remainingSeconds {
                        // Running state — countdown ring + time
                        CountdownRing(
                            remaining: remaining,
                            total: step.timerSeconds
                        )
                        .frame(width: 44, height: 44)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(formatSeconds(remaining))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                            Text("remaining")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button("Cancel") { onCancelTimer() }
                            .font(.caption)
                            .foregroundStyle(.red)
                    } else {
                        // Not started
                        HStack(spacing: 6) {
                            Image(systemName: "timer")
                                .foregroundStyle(.blue)
                            Text(step.timerDisplayString)
                                .font(.subheadline)
                                .foregroundStyle(.blue)
                        }
                        Spacer()
                        Button("Start Timer") { onStartTimer() }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.blue.gradient)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    isTimerDone ? Color.green.opacity(0.4) : (isTimerRunning ? Color.blue.opacity(0.4) : Color.clear),
                    lineWidth: 1.5
                )
        )
    }

    private func formatSeconds(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Countdown ring

private struct CountdownRing: View {
    let remaining: Int
    let total: Int

    private var progress: Double {
        guard total > 0 else { return 0 }
        return Double(remaining) / Double(total)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.blue.opacity(0.2), lineWidth: 4)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.blue, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
        }
    }
}

// MARK: - Log sheet

struct LogPlayableRecipeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let recipe: PlayableRecipe
    let onLogged: () -> Void

    @State private var healthScore: Int = 0

    var body: some View {
        NavigationStack {
            List {
                Section("Meal Summary") {
                    HStack {
                        MacroSummaryChip(label: "Calories", value: recipe.totalCalories, unit: "kcal", color: .orange)
                        MacroSummaryChip(label: "Protein", value: recipe.totalProtein, unit: "g", color: .blue)
                        MacroSummaryChip(label: "Carbs", value: recipe.totalCarbs, unit: "g", color: .green)
                        MacroSummaryChip(label: "Fat", value: recipe.totalFat, unit: "g", color: .yellow)
                    }
                    .padding(.vertical, 4)
                }

                Section("Health Score (optional)") {
                    HStack {
                        Text("Score")
                        Spacer()
                        Picker("Health Score", selection: $healthScore) {
                            Text("None").tag(0)
                            ForEach(1...10, id: \.self) { score in
                                Text("\(score)/10").tag(score)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Log Meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Skip") {
                        dismiss()
                        onLogged()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    logEntry()
                } label: {
                    Text("Log — \(Int(recipe.totalCalories)) kcal")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.orange.gradient)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }
            }
        }
    }

    private func logEntry() {
        let entry = CalorieEntry(
            food: recipe.name,
            calories: recipe.totalCalories.rounded(),
            protein: recipe.totalProtein,
            carbs: recipe.totalCarbs,
            fat: recipe.totalFat,
            healthScore: healthScore == 0 ? nil : healthScore,
            time: DateHelpers.timeString(from: Date()),
            date: DateHelpers.startOfDay()
        )
        modelContext.insert(entry)
        dismiss()
        onLogged()
    }
}

// MARK: - Macro chip (log sheet)

private struct MacroSummaryChip: View {
    let label: String
    let value: Double
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(unit == "kcal" ? "\(Int(value))" : String(format: "%.0f", value))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    let recipe = PlayableRecipe(name: "Test Recipe")
    return PlayableRecipePlayerView(recipe: recipe)
        .modelContainer(for: [PlayableRecipe.self, PlayableStep.self, PlayableRecipeIngredient.self, CalorieEntry.self], inMemory: true)
}
