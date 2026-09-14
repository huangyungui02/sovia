import Foundation

struct ReflectionLens: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let artwork: Int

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
    let title: String
    let icon: String
    var id: String { title }

    static let samples = [
        ExplorationPrompt(title: "I'm facing a decision", icon: "arrow.triangle.branch"),
        ExplorationPrompt(title: "I'm feeling anxious", icon: "cloud"),
        ExplorationPrompt(title: "I want to understand myself", icon: "person.crop.circle"),
        ExplorationPrompt(title: "I need a different perspective", icon: "rectangle.3.group.bubble"),
        ExplorationPrompt(title: "Just explore", icon: "sparkles")
    ]
}
