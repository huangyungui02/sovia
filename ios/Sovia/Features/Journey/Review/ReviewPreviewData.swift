#if DEBUG
import Foundation
import SwiftData

extension PreviewData {
    static func makeReviewPreview(kind: ReviewKind) -> (container: ModelContainer, review: Review, period: ReviewPeriod) {
        guard kind == .weekly else { return makeLongerReviewPreview(kind: kind) }
        let container = makeModelContainer()
        let calendar = Calendar.current
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start,
              let weekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek),
              let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart) else {
            fatalError("Could not create weekly review preview dates")
        }

        func day(_ offset: Int) -> Date {
            (calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart)
                .addingTimeInterval(18 * 3_600)
        }

        let memories = [
            MemoryEntry(date: day(0), title: "I wanted to leave after another draining day",
                        summary: "After a difficult workday, quitting felt urgent. I was too tired to draw and worried I'd stay stuck if I waited.",
                        category: .dailyReflection),
            MemoryEntry(date: day(2), title: "Drawing felt like a little room to breathe",
                        summary: "I opened my sketchbook for the first time in weeks. I felt calmer afterward, even though I didn't finish anything.",
                        category: .chat),
            MemoryEntry(date: day(4), title: "A financial buffer would make leaving real",
                        summary: "Work frustrated me again, but instead of deciding to quit immediately, I began figuring out how much savings I'd need first.",
                        category: .dailyReflection),
            MemoryEntry(date: day(6), title: "I made time to draw again",
                        summary: "I drew on Sunday and noticed the same sense of calm I felt earlier in the week. I'm still unsure about earning from illustration.",
                        category: .chat),
        ]
        memories.forEach(container.mainContext.insert)

        let content = ReviewContent(
            title: "Learning to make room for change",
            summary: "Work remained the biggest source of frustration this week, especially when you were exhausted. Early on, leaving felt urgent. By the weekend, your thinking had become more concrete: you were considering the savings that would make a change possible. You also drew twice after barely touching your sketchbook, and both times it left you calmer. The wish for a different life seems steady, while the question of whether illustration could support you is still open.",
            highlights: [
                ReviewItem(title: "Started drawing again", content: "You picked up your sketchbook twice after weeks away from it."),
                ReviewItem(title: "Made leaving more concrete", content: "You began thinking about the savings you would need before changing jobs."),
            ],
            patterns: [
                ReviewItem(title: "Work frustration sharpens with exhaustion", content: "Thoughts of leaving came up after demanding workdays on Monday and Friday."),
                ReviewItem(title: "Drawing brings some calm", content: "After drawing on Wednesday and Sunday, you described feeling calmer both times."),
            ],
            changes: [
                ReviewItem(title: "From urgency to preparation", content: "At the start of the week, quitting felt immediate. By Friday, you were thinking about the financial buffer that might make it possible."),
            ],
            insights: [
                ReviewItem(title: "The question may be shifting", content: "It seems you may be less uncertain about wanting change than about how much financial uncertainty you can accept."),
            ],
            nextFocus: [
                ReviewItem(title: "Make leaving concrete", content: "Explore what would make a change feel realistically possible without rushing the decision."),
                ReviewItem(title: "Notice what restores your energy", content: "Pay attention to whether drawing continues to feel meaningful outside the most exhausting days."),
            ]
        )
        let review: Review
        do {
            review = try Review(kind: .weekly, periodStart: weekStart, content: content)
        } catch {
            fatalError("Could not create weekly review preview: \(error)")
        }
        container.mainContext.insert(review)
        return (container, review, ReviewPeriod(start: weekStart, end: weekEnd, kind: .weekly))
    }

    private static func makeLongerReviewPreview(kind: ReviewKind) ->
        (container: ModelContainer, review: Review, period: ReviewPeriod) {
        let container = makeModelContainer()
        let calendar = Calendar.current
        guard let current = calendar.dateInterval(of: kind.calendarComponent, for: .now),
              let start = calendar.date(byAdding: kind.calendarComponent, value: -1, to: current.start) else {
            fatalError("Could not create review preview dates")
        }
        let period = ReviewPeriod(start: start, end: current.start, kind: kind)
        let content = ReviewContent(
            title: kind == .monthly ? "Finding a steadier way forward" : "A year of making room for change",
            summary: kind == .monthly
                ? "This month, work remained tiring, but the question became more practical. You began considering what would make a career change possible and kept returning to drawing as something that restores your energy. The decision is still open, yet you have a clearer sense of what you need to learn before making it."
                : "This year brought a gradual shift from wishing for relief toward exploring what a different working life could actually look like. Work continued to demand more energy than you wanted to give it, while drawing remained a reliable source of meaning. You did not settle every question, but you began treating financial stability and creative work as conditions to understand together rather than opposing choices.",
            highlights: [ReviewItem(title: "Made the choice more concrete",
                                    content: "You began exploring the financial conditions for a change.")],
            patterns: [ReviewItem(title: "Drawing restores energy",
                                  content: "Across several reflections, making something helped you feel more present.")],
            changes: [ReviewItem(title: "From urgency to preparation",
                                 content: "Leaving once felt like an immediate escape. It now feels like a decision you can prepare for.")],
            insights: [ReviewItem(title: "A different question may matter",
                                  content: "You may be less unsure about wanting change than about how to make it sustainable.")],
            nextFocus: [ReviewItem(title: "Keep exploring the conditions for change",
                                   content: "Notice which practical steps make a different path feel possible.")]
        )
        let review = try! Review(kind: kind, periodStart: start, content: content)
        container.mainContext.insert(review)
        return (container, review, period)
    }
}
#endif
