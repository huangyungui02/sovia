import Foundation
import SwiftData

struct ReflectionTurn: Codable, Hashable {
    let userMessage: String?
    let coachResponse: String
}

extension Array where Element == ReflectionTurn {
    func removingInitialUserPrompt() -> [ReflectionTurn] {
        guard let first else { return self }
        return [ReflectionTurn(userMessage: nil, coachResponse: first.coachResponse)] + dropFirst()
    }
}

nonisolated struct MemoryKeywords: Codable, Equatable {
    var person: [String] = []
    var subject: [String] = []
    var event: [String] = []
    var state: [String] = []
    var pattern: [String] = []
    var value: [String] = []

    static let empty = MemoryKeywords()
}

enum MemoryCategory: String, Codable, CaseIterable {
    case onboarding
    case openReflection
    case oneTimeTask
    case dailyReflection

    static func generatedBy(taskCadence: TaskCadence?, isDailyReflection: Bool = false) -> MemoryCategory {
        switch taskCadence {
        case .oneTime: .oneTimeTask
        case .daily: .dailyReflection
        case nil: isDailyReflection ? .dailyReflection : .openReflection
        }
    }

    var isTaskConversation: Bool {
        self == .oneTimeTask || self == .dailyReflection
    }
}

@Model
final class MemoryEntry {
    #Index<MemoryEntry>([\.categoryRawValue, \.date])
    var id: UUID = UUID()
    var date: Date
    var title: String
    var summary: String
    var conversationData: Data = Data()
    var keywordsData: Data
    var categoryRawValue: String
    var soviaTaskID: UUID?

    init(
        id: UUID = UUID(),
        date: Date,
        title: String,
        summary: String,
        conversation: [ReflectionTurn] = [],
        keywords: MemoryKeywords = .empty,
        category: MemoryCategory,
        soviaTaskID: UUID? = nil
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.summary = summary
        conversationData = (try? JSONEncoder().encode(conversation)) ?? Data()
        keywordsData = (try? JSONEncoder().encode(keywords)) ?? Data()
        categoryRawValue = category.rawValue
        self.soviaTaskID = soviaTaskID
    }

    var category: MemoryCategory {
        MemoryCategory(rawValue: categoryRawValue) ?? .openReflection
    }

    static func latestDailyReflection(in context: ModelContext) throws -> MemoryEntry? {
        var query = FetchDescriptor<MemoryEntry>(predicate: #Predicate { $0.categoryRawValue == "dailyReflection" },
                                                sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    static func dailyReflection(on date: Date, in context: ModelContext, calendar: Calendar = .current) throws -> MemoryEntry? {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        var query = FetchDescriptor<MemoryEntry>(predicate: #Predicate {
            $0.categoryRawValue == "dailyReflection" && $0.date >= start && $0.date < end
        }, sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    var conversation: [ReflectionTurn] {
        guard !conversationData.isEmpty else { return [] }
        return (try? JSONDecoder().decode([ReflectionTurn].self, from: conversationData)) ?? []
    }

    var keywords: MemoryKeywords {
        guard !keywordsData.isEmpty else { return .empty }
        return (try? JSONDecoder().decode(MemoryKeywords.self, from: keywordsData)) ?? .empty
    }

    func deleteClearingActionOrigins(in context: ModelContext) throws {
        let memoryID = id
        let linkedActions = try context.fetch(
            FetchDescriptor<ActionItem>(predicate: #Predicate { $0.memoryID == memoryID })
        )
        linkedActions.forEach { $0.memoryID = nil }
        context.delete(self)
    }
}
