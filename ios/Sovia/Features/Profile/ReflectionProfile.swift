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
}
