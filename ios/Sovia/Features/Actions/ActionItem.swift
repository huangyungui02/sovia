import Foundation
import SwiftData

enum ActionStatus: String, CaseIterable {
    case active
    case paused
    case abandoned
    case completed
}

@Model
final class ActionItem {
    var id: UUID = UUID()
    var title: String
    var dueDate: Date
    var isComplete: Bool
    var isCancelled: Bool = false
    var cancellationReason: String = ""
    var completedAt: Date?
    var abandonedAt: Date?
    var createdAt: Date
    var memoryID: UUID?

    init(
        id: UUID = UUID(),
        title: String,
        dueDate: Date,
        isComplete: Bool = false,
        isAbandoned: Bool = false,
        cancellationReason: String = "",
        completedAt: Date? = nil,
        abandonedAt: Date? = nil,
        createdAt: Date = .now,
        memoryID: UUID? = nil
    ) {
        self.id = id
        let trimmedReason = cancellationReason.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasValidCancellation = isAbandoned && !trimmedReason.isEmpty
        let isValidCompletion = isComplete && !hasValidCancellation
        self.title = title
        self.dueDate = Self.endOfDay(containing: dueDate)
        self.isComplete = isValidCompletion
        self.isCancelled = hasValidCancellation
        self.cancellationReason = hasValidCancellation ? trimmedReason : ""
        self.completedAt = isValidCompletion ? (completedAt ?? createdAt) : nil
        self.abandonedAt = hasValidCancellation ? (abandonedAt ?? createdAt) : nil
        self.createdAt = createdAt
        self.memoryID = memoryID
    }

    static func endOfDay(containing date: Date, calendar: Calendar = .current) -> Date {
        guard let interval = calendar.dateInterval(of: .day, for: date) else { return date }
        return interval.end.addingTimeInterval(-1)
    }

    func status(at date: Date = .now) -> ActionStatus {
        if isCancelled { return .abandoned }
        if isComplete { return .completed }
        return dueDate < date ? .paused : .active
    }

    func isPending(on date: Date, asOf currentDate: Date = .now, calendar: Calendar = .current) -> Bool {
        guard status(at: currentDate) == .active else { return false }
        return calendar.startOfDay(for: date) <= calendar.startOfDay(for: dueDate)
    }

    var completionDate: Date {
        completedAt ?? dueDate
    }

    var abandonmentDate: Date {
        abandonedAt ?? createdAt
    }

    func markComplete(at date: Date = .now) {
        guard !isComplete, !isCancelled else { return }
        isComplete = true
        completedAt = date
    }

    func reopen() {
        guard isComplete, !isCancelled else { return }
        isComplete = false
        completedAt = nil
    }

    func abandon(reason: String, at date: Date = .now) {
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isComplete, !isCancelled, !trimmedReason.isEmpty else { return }
        isComplete = false
        isCancelled = true
        cancellationReason = trimmedReason
        completedAt = nil
        abandonedAt = date
    }

    func restore() {
        guard isCancelled else { return }
        isComplete = false
        isCancelled = false
        cancellationReason = ""
        abandonedAt = nil
    }
}
