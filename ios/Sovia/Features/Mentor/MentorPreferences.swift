import Foundation
import SwiftData

struct MentorConfiguration: Codable, Equatable, Sendable {
    var styles: [String]
    var approaches: [String]
    var perspectives: [String]
    var version: Int

    static let defaultConfiguration = MentorConfiguration(
        styles: ["warm", "direct", "candid"],
        approaches: ["explore", "challenge"],
        perspectives: ["systems_thinking", "stoicism", "behavioral_science"],
        version: 1
    )
}

@Model
final class MentorPreferences {
    var styles: [String] = []
    var approaches: [String] = []
    var perspectives: [String] = []
    var configurationVersion: Int = 1

    init(configuration: MentorConfiguration = .defaultConfiguration) {
        styles = configuration.styles
        approaches = configuration.approaches
        perspectives = configuration.perspectives
        configurationVersion = configuration.version
    }

    var configuration: MentorConfiguration {
        MentorConfiguration(
            styles: styles,
            approaches: approaches,
            perspectives: perspectives,
            version: configurationVersion
        )
    }

    func apply(_ configuration: MentorConfiguration) {
        styles = configuration.styles
        approaches = configuration.approaches
        perspectives = configuration.perspectives
        configurationVersion = configuration.version
    }
}

enum MentorDimension: String, CaseIterable, Identifiable {
    case style
    case approach
    case perspective

    var id: Self { self }

    var title: String {
        switch self {
        case .style: String(localized: "Style")
        case .approach: String(localized: "Approach")
        case .perspective: String(localized: "Perspective")
        }
    }

    var question: String {
        switch self {
        case .style: String(localized: "How should Sovia feel?")
        case .approach: String(localized: "How should Sovia help you?")
        case .perspective: String(localized: "What perspectives should Sovia think with?")
        }
    }

    var options: [MentorOption] {
        switch self {
        case .style:
            [
                MentorOption(id: "warm", title: String(localized: "Warm"), detail: String(localized: "Supportive, empathetic, and encouraging.")),
                MentorOption(id: "calm", title: String(localized: "Calm"), detail: String(localized: "Grounded, patient, and steady.")),
                MentorOption(id: "direct", title: String(localized: "Direct"), detail: String(localized: "Clear, straightforward, and to the point.")),
                MentorOption(id: "candid", title: String(localized: "Candid"), detail: String(localized: "Honest, even when the truth may be uncomfortable.")),
                MentorOption(id: "playful", title: String(localized: "Playful"), detail: String(localized: "Light, lively, and comfortable using humor.")),
            ]
        case .approach:
            [
                MentorOption(id: "explore", title: String(localized: "Explore"), detail: String(localized: "Ask thoughtful questions that help you discover your own answers.")),
                MentorOption(id: "clarify", title: String(localized: "Clarify"), detail: String(localized: "Help you untangle your thoughts and see things more clearly.")),
                MentorOption(id: "advise", title: String(localized: "Advise"), detail: String(localized: "Offer perspectives, recommendations, and concrete next steps.")),
                MentorOption(id: "challenge", title: String(localized: "Challenge"), detail: String(localized: "Question your assumptions and point out what you may be missing.")),
            ]
        case .perspective:
            [
                MentorOption(id: "systems_thinking", title: String(localized: "Systems Thinking"), detail: String(localized: "See patterns, connections, root causes, and the bigger picture.")),
                MentorOption(id: "stoicism", title: String(localized: "Stoicism"), detail: String(localized: "Focus on what you can control, accept what you can't, and choose how to respond.")),
                MentorOption(id: "existentialism", title: String(localized: "Existentialism"), detail: String(localized: "Explore what truly matters to you and make choices with greater intention.")),
                MentorOption(id: "behavioral_science", title: String(localized: "Behavioral Science"), detail: String(localized: "Understand what drives your behavior and turn insight into practical change.")),
                MentorOption(id: "acceptance_commitment", title: String(localized: "Acceptance & Commitment"), detail: String(localized: "Make room for difficult thoughts and feelings while acting on what matters to you.")),
                MentorOption(id: "attachment_theory", title: String(localized: "Attachment Theory"), detail: String(localized: "Understand how needs for closeness and safety shape your patterns in relationships.")),
            ]
        }
    }

    func selections(in configuration: MentorConfiguration) -> [String] {
        switch self {
        case .style: configuration.styles
        case .approach: configuration.approaches
        case .perspective: configuration.perspectives
        }
    }

    func optionsPrioritizingSelection(in configuration: MentorConfiguration) -> [MentorOption] {
        let selectedIDs = selections(in: configuration)
        let selected = selectedIDs.compactMap { selectedID in
            options.first { $0.id == selectedID }
        }
        let selectedSet = Set(selectedIDs)
        return selected + options.filter { !selectedSet.contains($0.id) }
    }

    func setSelections(_ selections: [String], in configuration: inout MentorConfiguration) {
        switch self {
        case .style: configuration.styles = selections
        case .approach: configuration.approaches = selections
        case .perspective: configuration.perspectives = selections
        }
    }
}

struct MentorOption: Identifiable {
    let id: String
    let title: String
    let detail: String
}
