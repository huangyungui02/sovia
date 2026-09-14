import Foundation
import SwiftData

@Model
final class MemoryEntry {
    var date: Date
    var category: String
    var title: String
    var detail: String
    var artwork: Int

    init(date: Date, category: String, title: String, detail: String, artwork: Int) {
        self.date = date
        self.category = category
        self.title = title
        self.detail = detail
        self.artwork = artwork
    }

    static var samples: [MemoryEntry] {
        let calendar = Calendar.current
        return [
            MemoryEntry(date: calendar.date(byAdding: .day, value: -2, to: .now) ?? .now, category: "Insights", title: "I'm more afraid of wasting time than of failure.", detail: "What worries you most isn't short-term income, but the possibility of looking back and feeling you chose the wrong path.", artwork: 0),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -19, to: .now) ?? .now, category: "Decisions", title: "I need market feedback, not more analysis.", detail: "You've revisited your product direction multiple times. What you need now is real-world validation.", artwork: 1),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -68, to: .now) ?? .now, category: "Turning Points", title: "Freedom matters to me more than stability.", detail: "This theme has come up in different conversations. It seems to be a core value for you.", artwork: 2),
            MemoryEntry(date: calendar.date(byAdding: .day, value: -104, to: .now) ?? .now, category: "Insights", title: "I tend to overthink when there's no clear feedback.", detail: "When progress feels slow, you often start questioning the entire direction instead of adjusting the execution.", artwork: 3)
        ]
    }
}
