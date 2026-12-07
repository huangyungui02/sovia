import Foundation
import SwiftData

@Model
final class Review {
    #Index<Review>([\.periodStart])
    var id: UUID = UUID()
    var kindRawValue: String
    var periodStart: Date
    var createdAt: Date
    var contentData: Data

    init(id: UUID = UUID(), kind: ReviewKind, periodStart: Date, createdAt: Date = .now,
         content: ReviewContent) throws {
        self.id = id
        kindRawValue = kind.rawValue
        self.periodStart = periodStart
        self.createdAt = createdAt
        contentData = try JSONEncoder().encode(content)
    }

    var kind: ReviewKind { ReviewKind(rawValue: kindRawValue)! }
    var content: ReviewContent? { try? JSONDecoder().decode(ReviewContent.self, from: contentData) }

    func period(calendar: Calendar) -> ReviewPeriod? {
        guard let end = calendar.date(byAdding: kind.calendarComponent, value: 1, to: periodStart) else {
            return nil
        }
        return ReviewPeriod(start: periodStart, end: end, kind: kind)
    }

    @MainActor
    static func saveGenerated(_ content: ReviewContent, for period: ReviewPeriod,
                              in context: ModelContext) throws -> Review {
        do {
            let review = try Review(kind: period.kind, periodStart: period.start, content: content)
            context.insert(review)
            try context.save()
            return review
        } catch {
            context.rollback()
            throw error
        }
    }
}
