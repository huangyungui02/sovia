import Foundation

struct ReflectionLens: Identifiable, Hashable {
    let id: String
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource
    let artwork: Int

    var localizedTitle: String { String(localized: title) }
    var localizedSubtitle: String { String(localized: subtitle) }

    static func == (lhs: ReflectionLens, rhs: ReflectionLens) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    var icon: String {
        switch id {
        case "first-principles": "scope"
        case "stoicism": "circle.dashed"
        case "existentialism": "person.crop.circle"
        default: "point.3.connected.trianglepath.dotted"
        }
    }

    static let samples = [
        ReflectionLens(id: "first-principles", title: "First Principles", subtitle: "Get to what's essential", artwork: 0),
        ReflectionLens(id: "stoicism", title: "Stoicism", subtitle: "Focus on what you can control", artwork: 1),
        ReflectionLens(id: "existentialism", title: "Existentialism", subtitle: "Meaning, choice, and responsibility", artwork: 2),
        ReflectionLens(id: "systems-thinking", title: "Systems Thinking", subtitle: "See the bigger picture", artwork: 3)
    ]
}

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
