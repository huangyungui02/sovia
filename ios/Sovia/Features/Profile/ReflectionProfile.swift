import Foundation
import SwiftData

@Model
final class ReflectionProfile {
    var biography: String = ""
    var chapter: String
    var chapterDetail: String
    var matters: [String]
    var goals: [String]
    var goalHorizons: [String] = []
    var belief: String = ""
    var patterns: [String] = []
    var strengths: [String] = []
    var challenges: [String] = []
    var tensions: [String]

    init(
        biography: String = "",
        chapter: String,
        chapterDetail: String,
        matters: [String],
        goals: [String],
        goalHorizons: [String] = [],
        belief: String = "",
        patterns: [String] = [],
        strengths: [String] = [],
        challenges: [String] = [],
        tensions: [String]
    ) {
        self.biography = biography
        self.chapter = chapter
        self.chapterDetail = chapterDetail
        self.matters = matters
        self.goals = goals
        self.goalHorizons = goalHorizons
        self.belief = belief
        self.patterns = patterns
        self.strengths = strengths
        self.challenges = challenges
        self.tensions = tensions
    }
}

extension ReflectionProfile {
    convenience init() {
        self.init(chapter: "", chapterDetail: "", matters: [], goals: [], tensions: [])
    }

    func apply(_ patch: ProfilePatch) {
        if let value = patch.biography?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            biography = value
        }
        if let value = patch.chapter?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            chapter = value
        }
        if let value = patch.chapterDetail?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            chapterDetail = value
        }
        if let value = patch.belief?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            belief = value
        }

        Self.appendNew(patch.mattersToAdd, to: &matters)
        Self.appendNew(patch.goalsToAdd, to: &goals)
        Self.appendNew(patch.patternsToAdd, to: &patterns)
        Self.appendNew(patch.strengthsToAdd, to: &strengths)
        Self.appendNew(patch.challengesToAdd, to: &challenges)
        Self.appendNew(patch.tensionsToAdd, to: &tensions)
    }

    private static func appendNew(_ additions: [String], to values: inout [String]) {
        for addition in additions {
            let value = addition.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            if !values.contains(where: { $0.localizedCaseInsensitiveCompare(value) == .orderedSame }) {
                values.append(value)
            }
        }
    }
}
