import Foundation
import SwiftData

@Model
final class MemoryEntry {
    var date: Date
    var category: String
    var title: String
    var detail: String
    var artwork: Int

    init(date: Date, category: String, title: String, detail: String, artwork: Int) {
        self.date = date
        self.category = category
        self.title = title
        self.detail = detail
        self.artwork = artwork
    }
}
