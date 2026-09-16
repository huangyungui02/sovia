import Foundation

struct ExplorationPrompt: Identifiable {
    let id: String
    let title: LocalizedStringResource
    let icon: String

    var localizedTitle: String { String(localized: title) }

    static let samples = [
        ExplorationPrompt(id: "decision", title: "I'm facing a decision", icon: "arrow.triangle.branch"),
        ExplorationPrompt(id: "anxious", title: "I'm feeling anxious", icon: "cloud"),
        ExplorationPrompt(id: "self-understanding", title: "I want to understand myself", icon: "person.crop.circle"),
        ExplorationPrompt(id: "perspective", title: "I need a different perspective", icon: "rectangle.3.group.bubble"),
        ExplorationPrompt(id: "explore", title: "Just explore", icon: "sparkles")
    ]
}
