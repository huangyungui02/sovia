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
