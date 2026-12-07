import Foundation

nonisolated struct ReviewItem: Codable, Hashable {
    let title: String
    let content: String
}

nonisolated struct ReviewContent: Codable {
    let title: String
    let summary: String
    let highlights: [ReviewItem]
    let patterns: [ReviewItem]
    let changes: [ReviewItem]
    let insights: [ReviewItem]
    let nextFocus: [ReviewItem]

    enum CodingKeys: String, CodingKey {
        case title, summary, highlights, patterns, changes, insights
        case nextFocus = "next_focus"
        case nextFocusCamel = "nextFocus"
    }

    init(title: String, summary: String, highlights: [ReviewItem], patterns: [ReviewItem],
         changes: [ReviewItem], insights: [ReviewItem], nextFocus: [ReviewItem]) {
        self.title = title
        self.summary = summary
        self.highlights = highlights
        self.patterns = patterns
        self.changes = changes
        self.insights = insights
        self.nextFocus = nextFocus
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decode(String.self, forKey: .title)
        summary = try container.decode(String.self, forKey: .summary)
        highlights = try container.decode([ReviewItem].self, forKey: .highlights)
        patterns = try container.decode([ReviewItem].self, forKey: .patterns)
        changes = try container.decode([ReviewItem].self, forKey: .changes)
        insights = try container.decode([ReviewItem].self, forKey: .insights)
        nextFocus = try container.decodeIfPresent([ReviewItem].self, forKey: .nextFocus)
            ?? container.decode([ReviewItem].self, forKey: .nextFocusCamel)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(summary, forKey: .summary)
        try container.encode(highlights, forKey: .highlights)
        try container.encode(patterns, forKey: .patterns)
        try container.encode(changes, forKey: .changes)
        try container.encode(insights, forKey: .insights)
        try container.encode(nextFocus, forKey: .nextFocus)
    }

    func matches(_ searchTerm: String) -> Bool {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return true }
        let items = highlights + patterns + changes + insights + nextFocus
        return ([title, summary] + items.flatMap { [$0.title, $0.content] })
            .contains { $0.localizedCaseInsensitiveContains(term) }
    }
}
