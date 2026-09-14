import Foundation
import SwiftData

@Model
final class ActionItem {
    var title: String
    var category: String
    var secondaryTag: String
    var dueDate: Date
    var isComplete: Bool
    var createdAt: Date

    init(title: String, category: String, secondaryTag: String, dueDate: Date, isComplete: Bool = false, createdAt: Date = .now) {
        self.title = title
        self.category = category
        self.secondaryTag = secondaryTag
        self.dueDate = dueDate
        self.isComplete = isComplete
        self.createdAt = createdAt
    }

    static var samples: [ActionItem] {
        let calendar = Calendar.current
        return [
            ActionItem(title: "Validate if I can earn my first income from indie hacking", category: "Career", secondaryTag: "Experiment", dueDate: calendar.date(byAdding: .day, value: 6, to: .now) ?? .now),
            ActionItem(title: "Reach out to 3 people for honest feedback", category: "Product", secondaryTag: "Feedback", dueDate: calendar.date(byAdding: .day, value: 11, to: .now) ?? .now),
            ActionItem(title: "Spend 1 hour reading about a different perspective", category: "Learning", secondaryTag: "Growth", dueDate: calendar.date(byAdding: .day, value: 4, to: .now) ?? .now),
            ActionItem(title: "Write down what I value most", category: "Self-understanding", secondaryTag: "", dueDate: calendar.date(byAdding: .day, value: -4, to: .now) ?? .now, isComplete: true),
            ActionItem(title: "Review my current financial picture", category: "Finance", secondaryTag: "", dueDate: calendar.date(byAdding: .day, value: -6, to: .now) ?? .now, isComplete: true)
        ]
    }
}
