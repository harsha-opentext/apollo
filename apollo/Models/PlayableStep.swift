import Foundation
import SwiftData

@Model
final class PlayableStep {
    var id: UUID
    var title: String
    var stepDescription: String  // empty string = no description
    var timerSeconds: Int        // 0 = no timer
    var sortOrder: Int

    var recipe: PlayableRecipe?

    init(
        title: String,
        stepDescription: String = "",
        timerSeconds: Int = 0,
        sortOrder: Int = 0
    ) {
        self.id = UUID()
        self.title = title
        self.stepDescription = stepDescription
        self.timerSeconds = timerSeconds
        self.sortOrder = sortOrder
    }

    var hasTimer: Bool { timerSeconds > 0 }

    var timerDisplayString: String {
        let m = timerSeconds / 60
        let s = timerSeconds % 60
        if m > 0 && s > 0 { return "\(m)m \(s)s" }
        if m > 0 { return "\(m)m" }
        return "\(s)s"
    }
}
