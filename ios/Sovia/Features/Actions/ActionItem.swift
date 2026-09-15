import Foundation
import SwiftData

@Model
final class ActionItem {
    var title: String
    var dueDate: Date
    var isComplete: Bool
    var createdAt: Date

    init(title: String, dueDate: Date, isComplete: Bool = false, createdAt: Date = .now) {
        self.title = title
        self.dueDate = dueDate
        self.isComplete = isComplete
        self.createdAt = createdAt
    }
}
