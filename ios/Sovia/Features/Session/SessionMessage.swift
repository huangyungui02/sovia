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
    let dueInDays: Int

    var id: String { "\(title)-\(dueInDays)" }

    enum CodingKeys: String, CodingKey {
        case title
        case dueInDays = "due_in_days"
    }
}
