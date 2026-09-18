import Foundation
import SwiftData

@Model
final class ReflectionProfile {
    var aboutMe: String = ""
    var lifeContext: String = ""
    var values: [String] = []
    var currentFocus: [String] = []
    var goals: [String] = []
    var desiredChanges: [String] = []
    var tensions: [String] = []
    var patterns: [String] = []
    var strengths: [String] = []
    var challenges: [String] = []
    // Initial answers are retained locally, separately from the editable profile.
    var onboardingAnswers: [String] = []
    var onboardingCompletedAt: Date?

    init(
        aboutMe: String = "",
        lifeContext: String = "",
        values: [String] = [],
        currentFocus: [String] = [],
        goals: [String] = [],
        desiredChanges: [String] = [],
        patterns: [String] = [],
        strengths: [String] = [],
        challenges: [String] = [],
        tensions: [String] = []
    ) {
        self.aboutMe = aboutMe
        self.lifeContext = lifeContext
        self.values = values
        self.currentFocus = currentFocus
        self.goals = goals
        self.desiredChanges = desiredChanges
        self.patterns = patterns
        self.strengths = strengths
        self.challenges = challenges
        self.tensions = tensions
    }
}

extension ReflectionProfile {
    func apply(_ patch: ProfilePatch) {
        if let value = patch.aboutMe { aboutMe = value.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let value = patch.lifeContext { lifeContext = value.trimmingCharacters(in: .whitespacesAndNewlines) }
        Self.update(&currentFocus, adding: patch.currentFocusToAdd, removing: patch.currentFocusToRemove)
        Self.update(&values, adding: patch.valuesToAdd, removing: patch.valuesToRemove)
        Self.update(&goals, adding: patch.goalsToAdd, removing: patch.goalsToRemove)
        Self.update(&desiredChanges, adding: patch.desiredChangesToAdd, removing: patch.desiredChangesToRemove)
        Self.update(&tensions, adding: patch.tensionsToAdd, removing: patch.tensionsToRemove)
        Self.update(&patterns, adding: patch.patternsToAdd, removing: patch.patternsToRemove)
        Self.update(&strengths, adding: patch.strengthsToAdd, removing: patch.strengthsToRemove)
        Self.update(&challenges, adding: patch.challengesToAdd, removing: patch.challengesToRemove)
    }

    private static func update(_ values: inout [String], adding additions: [String], removing removals: [String]) {
        let removed = removals.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        values.removeAll { value in
            removed.contains { $0.localizedCaseInsensitiveCompare(value) == .orderedSame }
        }
        for addition in additions {
            let value = addition.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            if !values.contains(where: { $0.localizedCaseInsensitiveCompare(value) == .orderedSame }) {
                values.append(value)
            }
        }
    }
}
