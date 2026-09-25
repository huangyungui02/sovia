import Foundation
import SwiftData

struct DailyReflectionSnapshot {
    let startedAt: Date
    let previousCompletedAt: Date?
    let actions: [SessionActionContext]
    let memories: [SessionMemoryContext]

    var context: SessionDailyReflectionContext {
        SessionDailyReflectionContext(
            previousCompletedAt: previousCompletedAt?.ISO8601Format(),
            startedAt: startedAt.ISO8601Format()
        )
    }

    static func load(in context: ModelContext, at date: Date = .now, calendar: Calendar = .current) throws -> DailyReflectionSnapshot {
        let latest = try MemoryEntry.latestDailyReflection(in: context)?.date
        let yesterday = calendar.date(byAdding: .day, value: -1, to: date)!
        let previous = latest.flatMap { calendar.isDate($0, inSameDayAs: yesterday) ? $0 : nil }
        let start = previous ?? date.addingTimeInterval(-24 * 60 * 60)
        let actions = try context.fetch(FetchDescriptor<ActionItem>())
        let query = FetchDescriptor<MemoryEntry>(
            predicate: #Predicate { $0.date >= start && $0.date <= date },
            sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)]
        )
        return DailyReflectionSnapshot(
            startedAt: date,
            previousCompletedAt: previous,
            actions: SessionActionContext.selectForDailyReflection(from: actions, since: start, at: date),
            memories: try context.fetch(query).map { SessionMemoryContext(memory: $0) }
        )
    }
}
