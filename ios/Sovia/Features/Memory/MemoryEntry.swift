import Foundation
import SwiftData

struct ReflectionTurn: Codable, Hashable {
    let userMessage: String
    let coachResponse: String
}

@Model
final class MemoryEntry {
    var date: Date
    var category: String
    var title: String
    var detail: String
    var artwork: Int
    var conversationData: Data = Data()

    init(
        date: Date,
        category: String,
        title: String,
        detail: String,
        artwork: Int,
        conversation: [ReflectionTurn] = []
    ) {
        self.date = date
        self.category = category
        self.title = title
        self.detail = detail
        self.artwork = artwork
        conversationData = (try? JSONEncoder().encode(conversation)) ?? Data()
    }

    var conversation: [ReflectionTurn] {
        guard !conversationData.isEmpty else { return [] }
        return (try? JSONDecoder().decode([ReflectionTurn].self, from: conversationData)) ?? []
    }
}
