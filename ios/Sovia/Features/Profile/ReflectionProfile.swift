import Foundation
import SwiftData

@Model
final class ReflectionProfile {
    var chapter: String
    var chapterDetail: String
    var matters: [String]
    var goals: [String]
    var tensions: [String]

    init(chapter: String, chapterDetail: String, matters: [String], goals: [String], tensions: [String]) {
        self.chapter = chapter
        self.chapterDetail = chapterDetail
        self.matters = matters
        self.goals = goals
        self.tensions = tensions
    }

    static var sample: ReflectionProfile {
        ReflectionProfile(
            chapter: "Exploration",
            chapterDetail: "You're in a transition period, exploring a more autonomous way of life.",
            matters: ["Freedom", "Creativity", "Financial independence", "Deep thinking"],
            goals: ["Build a sustainable independent income", "Create products that matter", "Find a city that feels like home"],
            tensions: ["Freedom  ↔  Security", "Long-term vision  ↔  Short-term income", "Self-expectation  ↔  Reality"]
        )
    }
}
