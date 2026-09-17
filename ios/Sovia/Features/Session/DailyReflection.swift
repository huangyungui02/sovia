import Foundation
import SwiftData

@Model
final class DailyReflection {
    var startedAt: Date
    var completedAt: Date
    var title: String
    var summary: String

    init(startedAt: Date, completedAt: Date, title: String, summary: String) {
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.title = title
        self.summary = summary
    }

    static func latest(in context: ModelContext) throws -> DailyReflection? {
        var query = FetchDescriptor<DailyReflection>(sortBy: [SortDescriptor(\DailyReflection.completedAt, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    static func completed(on date: Date, in context: ModelContext, calendar: Calendar = .current) throws -> DailyReflection? {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        var query = FetchDescriptor<DailyReflection>(predicate: #Predicate {
            $0.completedAt >= start && $0.completedAt < end
        })
        query.fetchLimit = 1
        return try context.fetch(query).first
    }
}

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
        let previous = try DailyReflection.latest(in: context)?.completedAt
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
