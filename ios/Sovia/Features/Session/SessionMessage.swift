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
        patterns = profile.patterns
        strengths = profile.strengths
        challenges = profile.challenges
        tensions = profile.tensions
    }

    enum CodingKeys: String, CodingKey {
        case biography, chapter, matters, goals, patterns, strengths, challenges, tensions
        case chapterDetail = "chapter_detail"
    }
}

struct SessionActionContext: Encodable {
    let title: String
    let status: String
    let dueDate: String
    let completedAt: String?
    let abandonedAt: String?
    let cancellationReason: String?

    init(action: ActionItem, at date: Date) {
        title = action.title
        status = action.status(at: date).rawValue
        dueDate = action.dueDate.ISO8601Format()
        completedAt = action.isComplete ? action.completionDate.ISO8601Format() : nil
        abandonedAt = action.isCancelled ? action.abandonmentDate.ISO8601Format() : nil
        cancellationReason = action.isCancelled ? action.cancellationReason : nil
    }

    static func select(from actions: [ActionItem], at date: Date = .now, calendar: Calendar = .current) -> [SessionActionContext] {
        let sorted = actions.sorted { $0.dueDate < $1.dueDate }
        let active = sorted.filter { $0.status(at: date) == .active }.prefix(3)
        let today = sorted.filter { action in
            switch action.status(at: date) {
            case .active: false
            case .completed: calendar.isDate(action.completionDate, inSameDayAs: date)
            case .paused: calendar.isDate(action.dueDate, inSameDayAs: date)
            case .abandoned: calendar.isDate(action.abandonmentDate, inSameDayAs: date)
            }
        }
        return (Array(active) + today).map { SessionActionContext(action: $0, at: date) }
    }

    static func selectForDailyReflection(from actions: [ActionItem], since previous: Date?, at date: Date) -> [SessionActionContext] {
        let active = actions.filter { $0.status(at: date) == .active && $0.createdAt <= date }
            .sorted { $0.dueDate < $1.dueDate }.prefix(3)
        let completed = recent(.completed, date: \.completionDate)
        let paused = recent(.paused, date: \.dueDate)
        let cancelled = recent(.abandoned, date: \.abandonmentDate)
        return (Array(active) + completed + paused + cancelled).map { SessionActionContext(action: $0, at: date) }

        func recent(_ status: ActionStatus, date eventDate: KeyPath<ActionItem, Date>) -> [ActionItem] {
            Array(actions.filter {
                let event = $0[keyPath: eventDate]
                return $0.status(at: date) == status && event <= date && (previous.map { event > $0 } ?? true)
            }.sorted { $0[keyPath: eventDate] > $1[keyPath: eventDate] }.prefix(3))
        }
    }

    enum CodingKeys: String, CodingKey {
        case title, status
        case dueDate = "due_date"
        case completedAt = "completed_at"
        case abandonedAt = "abandoned_at"
        case cancellationReason = "cancellation_reason"
    }
}

struct SessionDailyReflectionContext: Encodable {
    let previousCompletedAt: String?
    let startedAt: String

    enum CodingKeys: String, CodingKey {
        case previousCompletedAt = "previous_completed_at"
        case startedAt = "started_at"
    }
}

struct SessionMemoryContext: Encodable {
    let title: String
    let summary: String
    let date: String
    let category: String

    init(memory: MemoryEntry) {
        title = memory.title
        summary = memory.summary
        date = memory.date.ISO8601Format()
        category = memory.category.rawValue
    }
}

struct ProfilePatch: Decodable {
    let biography: String?
    let chapter: String?
    let chapterDetail: String?
    let mattersToAdd: [String]
    let goalsToAdd: [String]
    let patternsToAdd: [String]
    let strengthsToAdd: [String]
    let challengesToAdd: [String]
    let tensionsToAdd: [String]

    enum CodingKeys: String, CodingKey {
        case biography, chapter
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
        mattersToAdd = try values.decodeIfPresent([String].self, forKey: .mattersToAdd) ?? []
        goalsToAdd = try values.decodeIfPresent([String].self, forKey: .goalsToAdd) ?? []
        patternsToAdd = try values.decodeIfPresent([String].self, forKey: .patternsToAdd) ?? []
        strengthsToAdd = try values.decodeIfPresent([String].self, forKey: .strengthsToAdd) ?? []
        challengesToAdd = try values.decodeIfPresent([String].self, forKey: .challengesToAdd) ?? []
        tensionsToAdd = try values.decodeIfPresent([String].self, forKey: .tensionsToAdd) ?? []
    }

    var hasChanges: Bool {
        [biography, chapter, chapterDetail]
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
