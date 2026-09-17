import Foundation
import SwiftData

enum MemoryCategory: String, Codable, CaseIterable, Identifiable {
    case selfReflection = "Self"
    case insight = "Insight"
    case connection = "Connection"

    var id: String { rawValue }
}

struct ReflectionTurn: Codable, Hashable {
    let userMessage: String
    let coachResponse: String
}

enum MemoryKind: String {
    case chat
    case dailyReflection
}

@Model
final class MemoryEntry {
    #Index<MemoryEntry>([\.kindRawValue, \.date])
    var date: Date
    var title: String
    var detail: String
    var artwork: Int // Retained for existing SwiftData records; no longer displayed.
    var categoryRawValue: String?
    var conversationData: Data = Data()
    var kindRawValue: String = "chat"

    init(
        date: Date,
        title: String,
        detail: String,
        artwork: Int = 0,
        category: MemoryCategory = .insight,
        conversation: [ReflectionTurn] = [],
        kind: MemoryKind = .chat
    ) {
        self.date = date
        self.title = title
        self.detail = detail
        self.artwork = artwork
        categoryRawValue = category.rawValue
        conversationData = (try? JSONEncoder().encode(conversation)) ?? Data()
        kindRawValue = kind.rawValue
    }

    var isDailyReflection: Bool { kindRawValue == MemoryKind.dailyReflection.rawValue }

    static func latestDailyReflection(in context: ModelContext) throws -> MemoryEntry? {
        var query = FetchDescriptor<MemoryEntry>(predicate: #Predicate { $0.kindRawValue == "dailyReflection" },
                                                sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    static func dailyReflection(on date: Date, in context: ModelContext, calendar: Calendar = .current) throws -> MemoryEntry? {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        var query = FetchDescriptor<MemoryEntry>(predicate: #Predicate {
            $0.kindRawValue == "dailyReflection" && $0.date >= start && $0.date < end
        }, sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    var category: MemoryCategory {
        MemoryCategory(rawValue: categoryRawValue ?? "") ?? .insight
    }

    var conversation: [ReflectionTurn] {
        guard !conversationData.isEmpty else { return [] }
        return (try? JSONDecoder().decode([ReflectionTurn].self, from: conversationData)) ?? []
    }
}
