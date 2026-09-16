import Foundation

struct SessionStreamEvent: Decodable {
    let type: String
    let delta: String?
    let options: [String]?
    let step: Int?
    let message: String?
}

struct SessionSummary: Decodable, Identifiable {
    let title: String
    let summary: String
    let memory: MemoryDraft
    let actions: [SuggestedAction]
    let profilePatch: ProfilePatch?

    var id: String { "\(title)-\(memory.title)" }

    enum CodingKeys: String, CodingKey {
        case title, summary, memory, actions
        case profilePatch = "profile_patch"
    }
}

struct SessionProfileContext: Encodable {
    let biography: String
    let chapter: String
    let chapterDetail: String
    let matters: [String]
    let goals: [String]
    let goalHorizons: [String]
    let belief: String
    let patterns: [String]
    let strengths: [String]
    let challenges: [String]
    let tensions: [String]

    init(profile: ReflectionProfile) {
        biography = profile.biography
        chapter = profile.chapter
        chapterDetail = profile.chapterDetail
        matters = profile.matters
        goals = profile.goals
        goalHorizons = profile.goalHorizons
        belief = profile.belief
        patterns = profile.patterns
        strengths = profile.strengths
        challenges = profile.challenges
        tensions = profile.tensions
    }

    enum CodingKeys: String, CodingKey {
        case biography, chapter, matters, goals, belief, patterns, strengths, challenges, tensions
        case chapterDetail = "chapter_detail"
        case goalHorizons = "goal_horizons"
    }
}

struct ProfilePatch: Decodable {
    let biography: String?
    let chapter: String?
    let chapterDetail: String?
    let belief: String?
    let mattersToAdd: [String]
    let goalsToAdd: [String]
    let patternsToAdd: [String]
    let strengthsToAdd: [String]
    let challengesToAdd: [String]
    let tensionsToAdd: [String]

    enum CodingKeys: String, CodingKey {
        case biography, chapter, belief
        case chapterDetail = "chapter_detail"
        case mattersToAdd = "matters_to_add"
        case goalsToAdd = "goals_to_add"
        case patternsToAdd = "patterns_to_add"
        case strengthsToAdd = "strengths_to_add"
        case challengesToAdd = "challenges_to_add"
        case tensionsToAdd = "tensions_to_add"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        biography = try values.decodeIfPresent(String.self, forKey: .biography)
        chapter = try values.decodeIfPresent(String.self, forKey: .chapter)
        chapterDetail = try values.decodeIfPresent(String.self, forKey: .chapterDetail)
        belief = try values.decodeIfPresent(String.self, forKey: .belief)
        mattersToAdd = try values.decodeIfPresent([String].self, forKey: .mattersToAdd) ?? []
        goalsToAdd = try values.decodeIfPresent([String].self, forKey: .goalsToAdd) ?? []
        patternsToAdd = try values.decodeIfPresent([String].self, forKey: .patternsToAdd) ?? []
        strengthsToAdd = try values.decodeIfPresent([String].self, forKey: .strengthsToAdd) ?? []
        challengesToAdd = try values.decodeIfPresent([String].self, forKey: .challengesToAdd) ?? []
        tensionsToAdd = try values.decodeIfPresent([String].self, forKey: .tensionsToAdd) ?? []
    }

    var hasChanges: Bool {
        [biography, chapter, chapterDetail, belief]
            .contains { !($0?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }
            || !mattersToAdd.isEmpty || !goalsToAdd.isEmpty || !patternsToAdd.isEmpty
            || !strengthsToAdd.isEmpty || !challengesToAdd.isEmpty || !tensionsToAdd.isEmpty
    }
}

struct MemoryDraft: Decodable {
    let title: String
    let summary: String
    let category: MemoryCategory

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        title = try values.decode(String.self, forKey: .title)
        summary = try values.decode(String.self, forKey: .summary)
        category = try values.decodeIfPresent(MemoryCategory.self, forKey: .category) ?? .insight
    }

    private enum CodingKeys: String, CodingKey {
        case title, summary, category
    }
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
