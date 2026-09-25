import Foundation
import SwiftData

struct SessionStreamEvent: Decodable {
    let type: String
    let delta: String?
    let options: [String]?
    let message: String?
}

struct SessionSummary: Decodable, Identifiable {
    let memory: MemoryDraft
    let actions: [SuggestedAction]
    let profilePatch: ProfilePatch
    let nextTask: NextTaskDraft?

    var id: String { memory.title }

    enum CodingKeys: String, CodingKey {
        case memory, actions
        case profilePatch = "profile_patch"
        case nextTask = "next_task"
    }
}

struct NextTaskDraft: Decodable {
    let title: String
    let description: String
    let prompt: String
}

struct SessionProfileContext: Encodable {
    let aboutMe: String
    let lifeContext: String
    let currentFocus: [String]
    let values: [String]
    let goals: [String]
    let desiredChanges: [String]
    let tensions: [String]
    let patterns: [String]
    let strengths: [String]
    let challenges: [String]

    init(profile: ReflectionProfile) {
        aboutMe = profile.aboutMe
        lifeContext = profile.lifeContext
        currentFocus = profile.currentFocus
        values = profile.values
        goals = profile.goals
        desiredChanges = profile.desiredChanges
        tensions = profile.tensions
        patterns = profile.patterns
        strengths = profile.strengths
        challenges = profile.challenges
    }
    enum CodingKeys: String, CodingKey {
        case aboutMe = "about_me"
        case lifeContext = "life_context"
        case currentFocus = "current_focus"
        case values = "values"
        case goals = "goals"
        case desiredChanges = "desired_changes"
        case tensions = "tensions"
        case patterns = "patterns"
        case strengths = "strengths"
        case challenges = "challenges"
    }
}

struct SessionMentorContext: Encodable, Equatable {
    let styles: [String]
    let approaches: [String]
    let lenses: [String]

    init(configuration: MentorConfiguration) {
        styles = configuration.styles
        approaches = configuration.approaches
        lenses = configuration.lenses
    }
}

struct SessionActionContext: Encodable {
    let title: String
    let status: String
    let dueDate: String
    let createdAt: String
    let completedAt: String?
    let abandonedAt: String?
    let cancellationReason: String?

    init(action: ActionItem, at date: Date) {
        title = action.title
        status = action.status(at: date).rawValue
        dueDate = action.dueDate.ISO8601Format()
        createdAt = action.createdAt.ISO8601Format()
        completedAt = action.isComplete ? action.completionDate.ISO8601Format() : nil
        abandonedAt = action.isCancelled ? action.abandonmentDate.ISO8601Format() : nil
        cancellationReason = action.isCancelled ? action.cancellationReason : nil
    }

    @MainActor
    static func recentlyCreated(in context: ModelContext, at date: Date = .now) throws -> [SessionActionContext] {
        let cutoff = date.addingTimeInterval(-24 * 60 * 60)
        let query = FetchDescriptor<ActionItem>(
            predicate: #Predicate { $0.createdAt >= cutoff && $0.createdAt <= date },
            sortBy: [SortDescriptor(\ActionItem.createdAt, order: .reverse)]
        )
        return try context.fetch(query).map { SessionActionContext(action: $0, at: date) }
    }

    static func selectForDailyReflection(from actions: [ActionItem], since start: Date, at date: Date) -> [SessionActionContext] {
        func inWindow(_ event: Date) -> Bool { event >= start && event <= date }

        return actions.compactMap { action -> (ActionItem, Date)? in
            guard action.createdAt <= date else { return nil }
            let status = action.status(at: date)
            var events: [Date] = []
            if inWindow(action.createdAt) { events.append(action.createdAt) }
            switch status {
            case .active:
                break
            case .paused:
                if inWindow(action.dueDate) { events.append(action.dueDate) }
            case .abandoned:
                if inWindow(action.abandonmentDate) { events.append(action.abandonmentDate) }
            case .completed:
                if inWindow(action.completionDate) { events.append(action.completionDate) }
            }
            guard let latestEvent = events.max() else { return nil }
            return (action, latestEvent)
        }
        .sorted { $0.1 > $1.1 }
        .map { SessionActionContext(action: $0.0, at: date) }
    }

    enum CodingKeys: String, CodingKey {
        case title, status
        case dueDate = "due_date"
        case createdAt = "created_at"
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

struct SessionTaskContext: Encodable {
    let title: String
    let prompt: String
    let cadence: String

    init(task: SoviaTask) {
        title = task.displayTitle
        prompt = task.sessionPrompt
        cadence = task.cadenceRawValue
    }
}

struct SessionMemoryContext: Encodable {
    let title: String
    let summary: String
    let date: String

    init(memory: MemoryEntry) {
        title = memory.title
        summary = memory.summary
        date = memory.date.ISO8601Format()
    }

    @MainActor
    static func latest(in context: ModelContext, limit: Int = 5) throws -> [SessionMemoryContext] {
        var query = FetchDescriptor<MemoryEntry>(
            sortBy: [SortDescriptor(\MemoryEntry.date, order: .reverse)]
        )
        query.fetchLimit = limit
        return try context.fetch(query).map(SessionMemoryContext.init)
    }
}

struct ProfilePatch: Decodable {
    let aboutMe: String?
    let lifeContext: String?
    let currentFocusToAdd: [String]
    let currentFocusToRemove: [String]
    let valuesToAdd: [String]
    let valuesToRemove: [String]
    let goalsToAdd: [String]
    let goalsToRemove: [String]
    let desiredChangesToAdd: [String]
    let desiredChangesToRemove: [String]
    let tensionsToAdd: [String]
    let tensionsToRemove: [String]
    let patternsToAdd: [String]
    let patternsToRemove: [String]
    let strengthsToAdd: [String]
    let strengthsToRemove: [String]
    let challengesToAdd: [String]
    let challengesToRemove: [String]

    enum CodingKeys: String, CodingKey {
        case aboutMe = "about_me"
        case lifeContext = "life_context"
        case currentFocusToAdd = "current_focus_to_add"
        case currentFocusToRemove = "current_focus_to_remove"
        case valuesToAdd = "values_to_add"
        case valuesToRemove = "values_to_remove"
        case goalsToAdd = "goals_to_add"
        case goalsToRemove = "goals_to_remove"
        case desiredChangesToAdd = "desired_changes_to_add"
        case desiredChangesToRemove = "desired_changes_to_remove"
        case tensionsToAdd = "tensions_to_add"
        case tensionsToRemove = "tensions_to_remove"
        case patternsToAdd = "patterns_to_add"
        case patternsToRemove = "patterns_to_remove"
        case strengthsToAdd = "strengths_to_add"
        case strengthsToRemove = "strengths_to_remove"
        case challengesToAdd = "challenges_to_add"
        case challengesToRemove = "challenges_to_remove"
    }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        aboutMe = try values.decodeIfPresent(String.self, forKey: .aboutMe)
        lifeContext = try values.decodeIfPresent(String.self, forKey: .lifeContext)
        currentFocusToAdd = try values.decodeIfPresent([String].self, forKey: .currentFocusToAdd) ?? []
        currentFocusToRemove = try values.decodeIfPresent([String].self, forKey: .currentFocusToRemove) ?? []
        valuesToAdd = try values.decodeIfPresent([String].self, forKey: .valuesToAdd) ?? []
        valuesToRemove = try values.decodeIfPresent([String].self, forKey: .valuesToRemove) ?? []
        goalsToAdd = try values.decodeIfPresent([String].self, forKey: .goalsToAdd) ?? []
        goalsToRemove = try values.decodeIfPresent([String].self, forKey: .goalsToRemove) ?? []
        desiredChangesToAdd = try values.decodeIfPresent([String].self, forKey: .desiredChangesToAdd) ?? []
        desiredChangesToRemove = try values.decodeIfPresent([String].self, forKey: .desiredChangesToRemove) ?? []
        tensionsToAdd = try values.decodeIfPresent([String].self, forKey: .tensionsToAdd) ?? []
        tensionsToRemove = try values.decodeIfPresent([String].self, forKey: .tensionsToRemove) ?? []
        patternsToAdd = try values.decodeIfPresent([String].self, forKey: .patternsToAdd) ?? []
        patternsToRemove = try values.decodeIfPresent([String].self, forKey: .patternsToRemove) ?? []
        strengthsToAdd = try values.decodeIfPresent([String].self, forKey: .strengthsToAdd) ?? []
        strengthsToRemove = try values.decodeIfPresent([String].self, forKey: .strengthsToRemove) ?? []
        challengesToAdd = try values.decodeIfPresent([String].self, forKey: .challengesToAdd) ?? []
        challengesToRemove = try values.decodeIfPresent([String].self, forKey: .challengesToRemove) ?? []
    }
    var hasChanges: Bool {
        aboutMe != nil || lifeContext != nil
            || !currentFocusToAdd.isEmpty
            || !currentFocusToRemove.isEmpty
            || !valuesToAdd.isEmpty
            || !valuesToRemove.isEmpty
            || !goalsToAdd.isEmpty
            || !goalsToRemove.isEmpty
            || !desiredChangesToAdd.isEmpty
            || !desiredChangesToRemove.isEmpty
            || !tensionsToAdd.isEmpty
            || !tensionsToRemove.isEmpty
            || !patternsToAdd.isEmpty
            || !patternsToRemove.isEmpty
            || !strengthsToAdd.isEmpty
            || !strengthsToRemove.isEmpty
            || !challengesToAdd.isEmpty
            || !challengesToRemove.isEmpty
    }
    var suggestions: [(title: String, details: String)] {
        var result: [(title: String, details: String)] = []
        if let value = aboutMe { result.append((String(localized: "About Me"), value.isEmpty ? String(localized: "Clear this field") : value)) }
        if let value = lifeContext { result.append((String(localized: "Life Context"), value.isEmpty ? String(localized: "Clear this field") : value)) }
        if !currentFocusToAdd.isEmpty || !currentFocusToRemove.isEmpty {
            let details = currentFocusToAdd.map { "+ " + $0 } + currentFocusToRemove.map { "− " + $0 }
            result.append((String(localized: "Current Focus"), details.joined(separator: "\n")))
        }
        if !valuesToAdd.isEmpty || !valuesToRemove.isEmpty {
            let details = valuesToAdd.map { "+ " + $0 } + valuesToRemove.map { "− " + $0 }
            result.append((String(localized: "What Matters to Me"), details.joined(separator: "\n")))
        }
        if !goalsToAdd.isEmpty || !goalsToRemove.isEmpty {
            let details = goalsToAdd.map { "+ " + $0 } + goalsToRemove.map { "− " + $0 }
            result.append((String(localized: "Long-Term Goals"), details.joined(separator: "\n")))
        }
        if !desiredChangesToAdd.isEmpty || !desiredChangesToRemove.isEmpty {
            let details = desiredChangesToAdd.map { "+ " + $0 } + desiredChangesToRemove.map { "− " + $0 }
            result.append((String(localized: "Desired Changes"), details.joined(separator: "\n")))
        }
        if !tensionsToAdd.isEmpty || !tensionsToRemove.isEmpty {
            let details = tensionsToAdd.map { "+ " + $0 } + tensionsToRemove.map { "− " + $0 }
            result.append((String(localized: "Inner Tensions"), details.joined(separator: "\n")))
        }
        if !patternsToAdd.isEmpty || !patternsToRemove.isEmpty {
            let details = patternsToAdd.map { "+ " + $0 } + patternsToRemove.map { "− " + $0 }
            result.append((String(localized: "Behavioral Patterns"), details.joined(separator: "\n")))
        }
        if !strengthsToAdd.isEmpty || !strengthsToRemove.isEmpty {
            let details = strengthsToAdd.map { "+ " + $0 } + strengthsToRemove.map { "− " + $0 }
            result.append((String(localized: "Abilities & Strengths"), details.joined(separator: "\n")))
        }
        if !challengesToAdd.isEmpty || !challengesToRemove.isEmpty {
            let details = challengesToAdd.map { "+ " + $0 } + challengesToRemove.map { "− " + $0 }
            result.append((String(localized: "Constraints & Challenges"), details.joined(separator: "\n")))
        }
        return result
    }
}

struct MemoryDraft: Decodable {
    let title: String
    let summary: String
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
