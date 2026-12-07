import Foundation
import SwiftData
import Testing
@testable import Sovia

@MainActor
struct ReviewPeriodTests {
    @Test func monthAndYearReviewsAppearOnTheirLocalLastDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let septemberEnd = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 12)))
        let decemberEnd = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 12)))
        let month = try #require(ReviewPeriod.scheduled(on: septemberEnd, kind: .monthly, calendar: calendar))
        let year = try #require(ReviewPeriod.scheduled(on: decemberEnd, kind: .yearly, calendar: calendar))

        #expect(calendar.component(.day, from: month.start) == 1)
        #expect(calendar.component(.month, from: month.end) == 10)
        #expect(calendar.component(.year, from: year.start) == 2026)
        #expect(calendar.component(.year, from: year.end) == 2027)
        #expect(ReviewPeriod.scheduled(on: septemberEnd, kind: .yearly, calendar: calendar) == nil)
        #expect(ReviewPeriod.scheduled(on: decemberEnd.addingTimeInterval(-86_400),
                                       kind: .monthly, calendar: calendar) == nil)
        #expect(month.isDue(at: septemberEnd, calendar: calendar))
        #expect(!year.isDue(at: septemberEnd, calendar: calendar))
        #expect(month.formattedDateRange(locale: Locale(identifier: "zh_CN"), calendar: calendar).contains("2026"))
        #expect(year.formattedDateRange(locale: Locale(identifier: "en_US"), calendar: calendar) == "2026")
    }

    @Test func periodicRequestIncludesMemoriesProfilePreviousAndShorterReviews() throws {
        let start = try #require(ISO8601DateFormatter().date(from: "2026-09-01T00:00:00Z"))
        let end = try #require(ISO8601DateFormatter().date(from: "2026-10-01T00:00:00Z"))
        let period = ReviewPeriod(start: start, end: end, kind: .monthly)
        let content = ReviewContent(title: "Learning to pause", summary: "I thought about change.",
                                    highlights: [], patterns: [], changes: [], insights: [], nextFocus: [])
        let previous = try Review(kind: .monthly, periodStart: start.addingTimeInterval(-31 * 86_400),
                                          content: content)
        let weekly = try Review(kind: .weekly, periodStart: start.addingTimeInterval(7 * 86_400), content: content)
        let memory = MemoryEntry(date: start.addingTimeInterval(3_600), title: "A talk",
                                 summary: "I considered leaving.", category: .chat)
        let request = ReviewRequest(period: period, memories: [memory],
                                    profile: ReflectionProfile(aboutMe: "An illustrator"),
                                    previousReview: previous, sourceReviews: [weekly], now: end)
        let json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any])
        #expect(json["kind"] as? String == "monthly")
        #expect((json["memories"] as? [[String: Any]])?.first?["summary"] as? String == "I considered leaving.")
        #expect((json["profile"] as? [String: Any])?["about_me"] as? String == "An illustrator")
        #expect((json["previous_review"] as? [String: Any])?["review"] as? [String: Any] != nil)
        #expect((json["source_reviews"] as? [[String: Any]])?.first?["kind"] as? String == "weekly")
        #expect(json["generate_profile_patch"] as? Bool == false)
    }

    @Test func profilePatchIsRequestedOnlyOnPeriodLastDayForEveryCadence() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        calendar.firstWeekday = 2
        let dates: [(ReviewKind, DateComponents)] = [
            (.weekly, DateComponents(year: 2026, month: 9, day: 27, hour: 12)),
            (.monthly, DateComponents(year: 2026, month: 9, day: 30, hour: 12)),
            (.yearly, DateComponents(year: 2026, month: 12, day: 31, hour: 12)),
        ]

        for (kind, components) in dates {
            let dueDay = try #require(calendar.date(from: components))
            let period = try #require(ReviewPeriod.scheduled(on: dueDay, kind: kind, calendar: calendar))
            let nextDay = try #require(calendar.date(byAdding: .day, value: 1, to: dueDay))
            let memory = MemoryEntry(date: period.start, title: "A thought", summary: "I reflected.", category: .chat)

            #expect(period.isProfileUpdateDay(at: dueDay, calendar: calendar))
            #expect(!period.isProfileUpdateDay(at: nextDay, calendar: calendar))
            let currentRequest = ReviewRequest(period: period, memories: [memory], profile: nil,
                                               previousReview: nil, sourceReviews: [], now: dueDay,
                                               calendar: calendar)
            let pastRequest = ReviewRequest(period: period, memories: [memory], profile: nil,
                                            previousReview: nil, sourceReviews: [], now: nextDay,
                                            calendar: calendar)
            let currentJSON = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(currentRequest)) as? [String: Any])
            let pastJSON = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(pastRequest)) as? [String: Any])
            #expect(currentJSON["generate_profile_patch"] as? Bool == true)
            #expect(pastJSON["generate_profile_patch"] as? Bool == false)
        }
    }

    @Test func monthlyReviewPersistsWithoutAutomaticallyApplyingProfilePatch() throws {
        let schema = Schema([Review.self, ReflectionProfile.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let period = ReviewPeriod(start: start, end: start.addingTimeInterval(30 * 86_400), kind: .monthly)
        let content = ReviewContent(title: "A month of choices", summary: "I changed direction.",
                                    highlights: [], patterns: [], changes: [], insights: [], nextFocus: [])
        _ = try Review.saveGenerated(content, for: period, in: container.mainContext)

        let reloaded = ModelContext(container)
        let reviews = try reloaded.fetch(FetchDescriptor<Review>())
        #expect(reviews.count == 1)
        #expect(reviews[0].kind == .monthly)
        #expect(reviews[0].content?.title == "A month of choices")
        #expect(try reloaded.fetch(FetchDescriptor<ReflectionProfile>()).isEmpty)
    }
}
