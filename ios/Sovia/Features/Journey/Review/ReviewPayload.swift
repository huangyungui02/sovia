import Foundation

struct ReviewGeneration: Decodable {
    let review: ReviewContent
    let profilePatch: ProfilePatch

    enum CodingKeys: String, CodingKey {
        case review
        case profilePatch = "profile_patch"
    }
}

struct ReviewMemoryContext: Encodable {
    let date: String
    let title: String
    let summary: String

    @MainActor init(_ entry: MemoryEntry) {
        date = entry.date.ISO8601Format()
        title = entry.title
        summary = entry.summary
    }
}

struct ReviewRequest: Encodable {
    struct PreviousReview: Encodable {
        let periodStart: String
        let review: ReviewContent

        enum CodingKeys: String, CodingKey {
            case periodStart = "period_start"
            case review
        }
    }

    struct SourceReview: Encodable {
        let kind: ReviewKind
        let periodStart: String
        let review: ReviewContent

        enum CodingKeys: String, CodingKey {
            case kind, review
            case periodStart = "period_start"
        }
    }

    let kind: ReviewKind
    let periodStart: String
    let periodEnd: String
    let profile: SessionProfileContext?
    let previousReview: PreviousReview?
    let sourceReviews: [SourceReview]
    let memories: [ReviewMemoryContext]
    let generateProfilePatch: Bool

    @MainActor init(period: ReviewPeriod, memories: [MemoryEntry], profile: ReflectionProfile?,
                    previousReview: Review?, sourceReviews: [Review],
                    now: Date = .now, calendar: Calendar = .current) {
        kind = period.kind
        periodStart = period.start.ISO8601Format()
        periodEnd = period.end.ISO8601Format()
        self.profile = profile.map(SessionProfileContext.init)
        self.previousReview = previousReview.flatMap { saved in
            saved.content.map { PreviousReview(periodStart: saved.periodStart.ISO8601Format(), review: $0) }
        }
        self.sourceReviews = sourceReviews.compactMap { saved in
            guard let content = saved.content else { return nil }
            return SourceReview(kind: saved.kind, periodStart: saved.periodStart.ISO8601Format(), review: content)
        }
        self.memories = memories.map(ReviewMemoryContext.init)
        generateProfilePatch = period.isProfileUpdateDay(at: now, calendar: calendar)
    }

    enum CodingKeys: String, CodingKey {
        case kind, profile, memories
        case periodStart = "period_start"
        case periodEnd = "period_end"
        case previousReview = "previous_review"
        case sourceReviews = "source_reviews"
        case generateProfilePatch = "generate_profile_patch"
    }
}
