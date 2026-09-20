import Foundation
import SwiftData

struct ReflectionTurn: Codable, Hashable {
    let userMessage: String
    let coachResponse: String
}

enum MemoryCategory: String, Codable, CaseIterable {
    case onboarding
    case openReflection
    case oneTimeTask
    case checkIn
    case weeklyReview
    case monthlyReflection
    case yearInReview

    static func generatedBy(taskCadence: TaskCadence?, isCheckIn: Bool = false) -> MemoryCategory {
        switch taskCadence {
        case .oneTime: .oneTimeTask
        case .daily: .checkIn
        case .weekly: .weeklyReview
        case .monthly: .monthlyReflection
        case .yearly: .yearInReview
        case nil: isCheckIn ? .checkIn : .openReflection
        }
    }
}

@Model
final class MemoryEntry {
    #Index<MemoryEntry>([\.categoryRawValue, \.date])
    var date: Date
    var title: String
    var summary: String
    var conversationData: Data = Data()
    var categoryRawValue: String
    var soviaTaskID: UUID?

    init(
        date: Date,
        title: String,
        summary: String,
        conversation: [ReflectionTurn] = [],
        category: MemoryCategory,
        soviaTaskID: UUID? = nil
    ) {
        self.date = date
        self.title = title
        self.summary = summary
        conversationData = (try? JSONEncoder().encode(conversation)) ?? Data()
        categoryRawValue = category.rawValue
        self.soviaTaskID = soviaTaskID
    }

    var category: MemoryCategory {
        MemoryCategory(rawValue: categoryRawValue) ?? .openReflection
    }

    static func latestCheckIn(in context: ModelContext) throws -> MemoryEntry? {
        var query = FetchDescriptor<MemoryEntry>(predicate: #Predicate { $0.categoryRawValue == "checkIn" },
                                                sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    static func checkIn(on date: Date, in context: ModelContext, calendar: Calendar = .current) throws -> MemoryEntry? {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        var query = FetchDescriptor<MemoryEntry>(predicate: #Predicate {
            $0.categoryRawValue == "checkIn" && $0.date >= start && $0.date < end
        }, sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)])
        query.fetchLimit = 1
        return try context.fetch(query).first
    }

    var conversation: [ReflectionTurn] {
        guard !conversationData.isEmpty else { return [] }
        return (try? JSONDecoder().decode([ReflectionTurn].self, from: conversationData)) ?? []
    }
}
