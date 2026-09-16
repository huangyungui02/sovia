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

@Model
final class MemoryEntry {
    var date: Date
    var title: String
    var detail: String
    var artwork: Int // Retained for existing SwiftData records; no longer displayed.
    var categoryRawValue: String?
    var conversationData: Data = Data()

    init(
        date: Date,
        title: String,
        detail: String,
        artwork: Int = 0,
        category: MemoryCategory = .insight,
        conversation: [ReflectionTurn] = []
    ) {
        self.date = date
        self.title = title
        self.detail = detail
        self.artwork = artwork
        categoryRawValue = category.rawValue
        conversationData = (try? JSONEncoder().encode(conversation)) ?? Data()
    }

    var category: MemoryCategory {
        MemoryCategory(rawValue: categoryRawValue ?? "") ?? .insight
    }

    var conversation: [ReflectionTurn] {
        guard !conversationData.isEmpty else { return [] }
        return (try? JSONDecoder().decode([ReflectionTurn].self, from: conversationData)) ?? []
    }
}
