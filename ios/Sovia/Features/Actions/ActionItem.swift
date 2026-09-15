import Foundation
import SwiftData

@Model
final class ActionItem {
    var title: String
    var dueDate: Date
    var isComplete: Bool
    var isCancelled: Bool = false
    var cancellationReason: String = ""
    var createdAt: Date

    init(
        title: String,
        dueDate: Date,
        isComplete: Bool = false,
        isCancelled: Bool = false,
        cancellationReason: String = "",
        createdAt: Date = .now
    ) {
        let trimmedReason = cancellationReason.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasValidCancellation = isCancelled && !trimmedReason.isEmpty
        self.title = title
        self.dueDate = dueDate
        self.isComplete = hasValidCancellation ? false : isComplete
        self.isCancelled = hasValidCancellation
        self.cancellationReason = hasValidCancellation ? trimmedReason : ""
        self.createdAt = createdAt
    }

    var isInProgress: Bool {
        !isComplete && !isCancelled
    }

    func markComplete() {
        guard !isCancelled else { return }
        isComplete = true
    }

    func markInProgress() {
        guard !isCancelled else { return }
        isComplete = false
    }

    func cancel(reason: String) {
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isInProgress, !trimmedReason.isEmpty else { return }
        isComplete = false
        isCancelled = true
        cancellationReason = trimmedReason
    }

    func restore() {
        guard isCancelled else { return }
        isComplete = false
        isCancelled = false
        cancellationReason = ""
    }
}
