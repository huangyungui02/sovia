import Foundation
import SwiftData
import Testing
@testable import Sovia

@MainActor
struct DailyReflectionTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([ActionItem.self, MemoryEntry.self, ReflectionProfile.self])
        return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }

    @Test func actionsIncludeEveryEventInWindowOnlyOnce() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 25, hour: 12)))
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 24, hour: 20)))
        let old = start.addingTimeInterval(-1)
        var actions: [ActionItem] = [
            ActionItem(title: "Paused", dueDate: start, createdAt: old),
            ActionItem(title: "Abandoned", dueDate: .distantFuture, isAbandoned: true,
                       cancellationReason: "Changed plans", abandonedAt: now.addingTimeInterval(-60), createdAt: old),
            ActionItem(title: "Completed", dueDate: .distantFuture, isComplete: true,
                       completedAt: now.addingTimeInterval(-120), createdAt: old),
            ActionItem(title: "Created and completed", dueDate: .distantFuture, isComplete: true,
                       completedAt: now.addingTimeInterval(-180), createdAt: start),
            ActionItem(title: "Old active", dueDate: .distantFuture, createdAt: old),
            ActionItem(title: "Old paused", dueDate: old.addingTimeInterval(-86_400), createdAt: .distantPast),
            ActionItem(title: "Future", dueDate: .distantFuture, createdAt: now.addingTimeInterval(1)),
        ]
        for index in 1...4 {
            actions.append(ActionItem(title: "Created \(index)", dueDate: .distantFuture,
                                      createdAt: start.addingTimeInterval(Double(index))))
        }

        let selected = SessionActionContext.selectForDailyReflection(from: actions, since: start, at: now)
        let titles = selected.map(\.title)
        #expect(selected.count == 8)
        #expect(Set(titles) == Set(["Paused", "Abandoned", "Completed", "Created and completed",
                                   "Created 1", "Created 2", "Created 3", "Created 4"]))
        #expect(titles.filter { $0 == "Created and completed" }.count == 1)
    }

    @Test func yesterdayReflectionIncludesAllMemoriesSinceItsCompletion() throws {
        let container = try makeContainer()
        let context = container.mainContext
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let previous = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 24, hour: 9)))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 25, hour: 12)))
        for (title, date) in [
            ("Too old", previous.addingTimeInterval(-1)), ("Previous daily memory", previous),
            ("New memory", previous.addingTimeInterval(1)), ("At start", now),
            ("Future memory", now.addingTimeInterval(1)),
        ] {
            context.insert(MemoryEntry(date: date, title: title, summary: "Summary", category: date == previous ? .dailyReflection : .chat))
        }
        try context.save()
        let snapshot = try DailyReflectionSnapshot.load(in: context, at: now, calendar: calendar)
        #expect(snapshot.previousCompletedAt == previous)
        #expect(snapshot.memories.map(\.title) == ["At start", "New memory", "Previous daily memory"])
        for index in 1...6 {
            context.insert(MemoryEntry(date: previous.addingTimeInterval(Double(index) * 60), title: "Recent \(index)", summary: "Summary", category: .chat))
        }
        try context.save()
        let all = try DailyReflectionSnapshot.load(in: context, at: now, calendar: calendar)
        #expect(all.memories.count == 9)
        #expect(all.memories.map(\.title) == ["At start", "Recent 6", "Recent 5", "Recent 4", "Recent 3",
                                             "Recent 2", "Recent 1", "New memory", "Previous daily memory"])
        #expect(snapshot.memories.count == 3, "The snapshot must stay unchanged during the conversation")
    }

    @Test func noYesterdayReflectionUsesPrevious24HoursEvenWhenOlderReflectionExists() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        for (title, date, category) in [
            ("Older daily", now.addingTimeInterval(-48 * 3600), MemoryCategory.dailyReflection),
            ("Too old", now.addingTimeInterval(-86_401), .chat),
            ("At cutoff", now.addingTimeInterval(-86_400), .chat),
            ("Recent", now.addingTimeInterval(-60), .chat),
            ("Future", now.addingTimeInterval(1), .chat),
        ] {
            context.insert(MemoryEntry(date: date, title: title, summary: "Summary", category: category))
        }
        context.insert(ActionItem(title: "Recent action", dueDate: .distantFuture,
                                  createdAt: now.addingTimeInterval(-60)))
        context.insert(ActionItem(title: "Old action", dueDate: .distantFuture,
                                  createdAt: now.addingTimeInterval(-86_401)))
        try context.save()
        let snapshot = try DailyReflectionSnapshot.load(in: context, at: now)
        #expect(snapshot.previousCompletedAt == nil)
        #expect(snapshot.memories.map(\.title) == ["Recent", "At cutoff"])
        #expect(snapshot.actions.map(\.title) == ["Recent action"])
    }

    @Test func completionPersistsLocksLocalDayAndOpensFollowingDay() throws {
        let container = try makeContainer()
        let context = container.mainContext
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let completedAt = try #require(ISO8601DateFormatter().date(from: "2026-09-17T00:30:00+08:00"))
        #expect(try MemoryEntry.dailyReflection(on: completedAt, in: context, calendar: calendar) == nil)
        context.insert(MemoryEntry(date: completedAt, title: "Today's result", summary: "What I learned", category: .dailyReflection))
        try context.save()
        let reloaded = ModelContext(container)
        let result = try #require(try MemoryEntry.dailyReflection(on: completedAt.addingTimeInterval(600), in: reloaded, calendar: calendar))
        #expect(result.title == "Today's result")
        #expect(result.date == completedAt)
        let yesterday = calendar.startOfDay(for: completedAt).addingTimeInterval(-1)
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: completedAt)))
        #expect(try MemoryEntry.dailyReflection(on: yesterday, in: reloaded, calendar: calendar) == nil)
        #expect(try MemoryEntry.dailyReflection(on: tomorrow, in: reloaded, calendar: calendar) == nil)
    }
}

@MainActor
struct RecentChatActionTests {
    @Test func selectsActionsCreatedWithinThePrevious24Hours() throws {
        let schema = Schema([ActionItem.self])
        let container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        for (title, createdAt) in [
            ("Too old", now.addingTimeInterval(-86_401)),
            ("At cutoff", now.addingTimeInterval(-86_400)),
            ("Newest", now.addingTimeInterval(-60)),
            ("Future", now.addingTimeInterval(1)),
        ] {
            context.insert(ActionItem(title: title, dueDate: now.addingTimeInterval(86_400), createdAt: createdAt))
        }
        try context.save()

        let selected = try SessionActionContext.recentlyCreated(in: context, at: now)
        #expect(selected.map(\.title) == ["Newest", "At cutoff"])
        #expect(selected.first?.createdAt == now.addingTimeInterval(-60).ISO8601Format())
    }
}

@MainActor
struct DailyReflectionMemoryTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([ActionItem.self, MemoryEntry.self])
        return try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
    }

    @Test func deletingDailyMemoryRemovesDayLockAndRestoresPreviousCompletion() throws {
        let container = try ModelContainer(for: MemoryEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let now = Date.now
        let previous = now.addingTimeInterval(-86_400)
        context.insert(MemoryEntry(date: previous, title: "Yesterday", summary: "Summary", category: .dailyReflection))
        let today = MemoryEntry(date: now, title: "Today", summary: "Summary", category: .dailyReflection)
        context.insert(today)
        context.insert(MemoryEntry(date: now.addingTimeInterval(1), title: "Ordinary chat", summary: "Summary", category: .chat))
        try context.save()
        #expect(try MemoryEntry.latestDailyReflection(in: context)?.date == now)
        #expect(try MemoryEntry.dailyReflection(on: now, in: context) != nil)
        context.delete(today)
        try context.save()
        let reloaded = ModelContext(container)
        #expect(try MemoryEntry.dailyReflection(on: now, in: reloaded) == nil)
        #expect(try MemoryEntry.latestDailyReflection(in: reloaded)?.date == previous)
        #expect(try reloaded.fetch(FetchDescriptor<MemoryEntry>()).count == 2)
    }

    @Test func deletingMemoryClearsLinkedActionOriginsWithoutDeletingActions() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let memory = MemoryEntry(
            date: .now,
            title: "A useful insight",
            summary: "A summary",
            category: .chat
        )
        let linkedAction = ActionItem(title: "Try the next step", dueDate: .now, memoryID: memory.id)
        let manualAction = ActionItem(title: "Added manually", dueDate: .now)
        context.insert(memory)
        context.insert(linkedAction)
        context.insert(manualAction)
        try context.save()

        let savedContext = ModelContext(container)
        let savedMemory = try #require(savedContext.fetch(FetchDescriptor<MemoryEntry>()).first)
        let savedActions = try savedContext.fetch(FetchDescriptor<ActionItem>())
        #expect(savedActions.first { $0.title == linkedAction.title }?.memoryID == savedMemory.id)
        #expect(savedActions.first { $0.title == manualAction.title }?.memoryID == nil)

        try savedMemory.deleteClearingActionOrigins(in: savedContext)
        try savedContext.save()

        let reloaded = ModelContext(container)
        let actions = try reloaded.fetch(FetchDescriptor<ActionItem>())
        #expect(try reloaded.fetch(FetchDescriptor<MemoryEntry>()).isEmpty)
        #expect(actions.count == 2)
        #expect(actions.allSatisfy { $0.memoryID == nil })
    }

}
