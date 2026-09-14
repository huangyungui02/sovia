import Foundation

struct SessionStreamEvent: Decodable {
    let type: String
    let delta: String?
    let options: [String]?
    let step: Int?
    let message: String?
}

struct SessionSummary: Codable, Identifiable {
    let title: String
    let summary: String
    let memory: MemoryDraft
    let actions: [SuggestedAction]

    var id: String { "\(title)-\(memory.title)" }
}

struct MemoryDraft: Codable {
    let title: String
    let summary: String
    let category: String
}

struct SuggestedAction: Codable, Identifiable, Hashable {
    let title: String
    let category: String
    let tag: String
    let dueInDays: Int

    var id: String { "\(title)-\(category)-\(dueInDays)" }

    enum CodingKeys: String, CodingKey {
        case title, category, tag
        case dueInDays = "due_in_days"
    }
}
