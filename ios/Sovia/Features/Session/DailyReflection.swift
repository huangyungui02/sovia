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

    static func load(in context: ModelContext, at date: Date = .now) throws -> DailyReflectionSnapshot {
        let previous = try MemoryEntry.latestDailyReflection(in: context)?.date
        let actions = try context.fetch(FetchDescriptor<ActionItem>())
        var query = FetchDescriptor<MemoryEntry>(sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        if let previous {
            // Include the memory saved at the previous daily reflection's completion.
            query.predicate = #Predicate { $0.date >= previous && $0.date <= date }
        } else {
            query.predicate = #Predicate { $0.date <= date }
        }
        query.fetchLimit = 5
        return DailyReflectionSnapshot(
            startedAt: date,
            previousCompletedAt: previous,
            actions: SessionActionContext.selectForDailyReflection(from: actions, since: previous, at: date),
            memories: try context.fetch(query).map { SessionMemoryContext(memory: $0) }
        )
    }
}
