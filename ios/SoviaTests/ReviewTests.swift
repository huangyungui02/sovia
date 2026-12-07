import Foundation
import SwiftData
import Testing
@testable import Sovia

@MainActor
struct ReviewTests {
    @Test func reviewSearchIncludesSummaryAndSectionDetails() {
        let content = ReviewContent(
            title: "A quieter week",
            summary: "Work felt less urgent.",
            highlights: [], patterns: [ReviewItem(title: "Drawing restores energy", content: "Two evenings felt calmer.")],
            changes: [], insights: [], nextFocus: []
        )

        #expect(content.matches("QUIETER"))
        #expect(content.matches("less urgent"))
        #expect(content.matches("drawing"))
        #expect(content.matches("calmer"))
        #expect(!content.matches("travel"))
    }

    @Test func dateRangeUsesLocalizedIntervalAndShowsYearOnceWhenPossible() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 27)))
        let end = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 4)))
        let period = ReviewPeriod(start: start, end: end, kind: .weekly)

        let chinese = period.formattedDateRange(locale: Locale(identifier: "zh_CN"), calendar: calendar)
        #expect(chinese.contains("2026年9月27日"))
        #expect(chinese.contains("10月3日"))
        #expect(!chinese.contains("2026年10月3日"))

        let english = period.formattedDateRange(locale: Locale(identifier: "en_US"), calendar: calendar)
        #expect(english.contains("Sep 27"))
        #expect(english.contains("Oct 3, 2026"))

        let nextYear = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 3)))
        let yearEnd = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 27)))
        let crossing = ReviewPeriod(start: yearEnd, end: nextYear, kind: .weekly)
        let crossYearLabel = crossing.formattedDateRange(locale: Locale(identifier: "zh_CN"), calendar: calendar)
        #expect(crossYearLabel.contains("2026年12月27日"))
        #expect(crossYearLabel.contains("2027年1月2日"))
    }

    @Test func reviewAppearsOnSundayWithLocalMondayBoundariesAndEveryMemory() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        calendar.firstWeekday = 2
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 23, hour: 12)))
        let sunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 20, hour: 23)))
        let monday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 21, hour: 0)))
        let entries = [
            MemoryEntry(date: sunday, title: "Earlier", summary: "A", category: .chat),
            MemoryEntry(date: monday, title: "This week", summary: "B", category: .dailyReflection),
            MemoryEntry(date: sunday, title: "Onboarding", summary: "C", category: .onboarding),
        ]
        let period = try #require(ReviewPeriod.scheduled(on: sunday, kind: .weekly, calendar: calendar))
        #expect(Set(entries.filter { period.contains($0.date) }.map(\.title)) == Set(["Earlier", "Onboarding"]))
        #expect(period.end == monday)
        #expect(period.isDue(at: now, calendar: calendar))
        #expect(ReviewPeriod.scheduled(on: monday, kind: .weekly, calendar: calendar) == nil)
        let future = try #require(ReviewPeriod.scheduled(on: sunday.addingTimeInterval(7 * 86_400),
                                                        kind: .weekly, calendar: calendar))
        #expect(!future.isDue(at: now, calendar: calendar))
    }

    @Test func currentSundayShowsReviewPeriodIncludingEmptyWeeks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        calendar.firstWeekday = 2
        let sunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 27, hour: 12)))
        let monday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 21)))
        let wednesday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 23, hour: 12)))
        let memory = MemoryEntry(date: monday, title: "Start of week", summary: "A", category: .chat)

        let period = try #require(ReviewPeriod.scheduled(on: sunday, kind: .weekly, calendar: calendar))
        #expect(period.start == monday)
        #expect([memory].filter { period.contains($0.date) }.map(\.title) == ["Start of week"])
        #expect(period.isDue(at: sunday, calendar: calendar))
        #expect(!period.isDue(at: wednesday, calendar: calendar))
        #expect(ReviewPeriod.scheduled(on: sunday, kind: .weekly, calendar: calendar) != nil)
    }

    @Test func sundayStartCalendarOffersReviewOnSaturday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        calendar.firstWeekday = 1
        let sunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 20, hour: 10)))
        let saturday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 26, hour: 10)))
        let nextSunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 27)))
        let entry = MemoryEntry(date: sunday, title: "Sunday memory", summary: "A", category: .chat)

        let period = try #require(ReviewPeriod.scheduled(on: saturday, kind: .weekly, calendar: calendar))
        #expect(period.start == calendar.startOfDay(for: sunday))
        #expect(period.end == nextSunday)
        #expect([entry].filter { period.contains($0.date) }.map(\.title) == ["Sunday memory"])
        #expect(ReviewPeriod.scheduled(on: sunday, kind: .weekly, calendar: calendar) == nil)
    }

    @Test func weeklyWireFormatIncludesProfilePreviousReviewAndEveryMemorySummary() throws {
        let start = try #require(ISO8601DateFormatter().date(from: "2026-09-14T00:00:00Z"))
        let end = try #require(ISO8601DateFormatter().date(from: "2026-09-21T00:00:00Z"))
        let memory = MemoryEntry(
            date: start.addingTimeInterval(3600), title: "An important talk", summary: "I thought about leaving.",
            conversation: [ChatTurn(userMessage: "I might leave my job.", coachResponse: "What makes you think so?")],
            category: .dailyReflection
        )
        let profile = ReflectionProfile(aboutMe: "An illustrator")
        let priorContent = ReviewContent(title: "A week of waiting", summary: "I waited.",
                                               highlights: [], patterns: [], changes: [], insights: [], nextFocus: [])
        let prior = try Review(kind: .weekly, periodStart: start.addingTimeInterval(-7 * 86_400), content: priorContent)
        let request = ReviewRequest(period: ReviewPeriod(start: start, end: end, kind: .weekly),
                                    memories: [memory], profile: profile,
                                    previousReview: prior, sourceReviews: [], now: end)
        let json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any])
        let entries = try #require(json["memories"] as? [[String: Any]])
        #expect(json["kind"] as? String == "weekly")
        #expect(json["period_start"] != nil)
        #expect(json["period_end"] != nil)
        #expect(json["generate_profile_patch"] as? Bool == false)
        #expect((json["source_reviews"] as? [Any])?.isEmpty == true)
        #expect(Set(entries[0].keys) == Set(["date", "title", "summary"]))
        #expect((json["profile"] as? [String: Any])?["about_me"] as? String == "An illustrator")
        #expect(((json["previous_review"] as? [String: Any])?["review"] as? [String: Any])?["title"] as? String == "A week of waiting")

        let result = try JSONDecoder().decode(ReviewGeneration.self, from: Data("""
        {"review":{"title":"A week of choices","summary":"I thought about change.","highlights":[],"patterns":[],"changes":[],"insights":[],"next_focus":[]},"profile_patch":{"current_focus_to_add":["Explore a career change"]}}
        """.utf8))
        #expect(result.review.nextFocus.isEmpty)
        #expect(result.profilePatch.currentFocusToAdd == ["Explore a career change"])

        let schema = Schema([MemoryEntry.self, Review.self, ReflectionProfile.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        container.mainContext.insert(profile)
        _ = try Review.saveGenerated(result.review, for: ReviewPeriod(start: start, end: end, kind: .weekly),
                                           in: container.mainContext)
        let reloaded = ModelContext(container)
        let savedReviews = try reloaded.fetch(FetchDescriptor<Review>())
        let savedProfiles = try reloaded.fetch(FetchDescriptor<ReflectionProfile>())
        #expect(savedReviews.count == 1)
        #expect(savedReviews[0].content?.title == "A week of choices")
        #expect(savedProfiles.count == 1)
        #expect(savedProfiles[0].currentFocus.isEmpty)
    }

    @Test func emptyProfilePatchSavesReviewWithoutInventingAProfile() throws {
        let schema = Schema([MemoryEntry.self, Review.self, ReflectionProfile.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let content = ReviewContent(title: "An ordinary week", summary: "I took some time to think.",
                                          highlights: [], patterns: [], changes: [], insights: [], nextFocus: [])
        let patch = try JSONDecoder().decode(ProfilePatch.self, from: Data("{}".utf8))
        let result = ReviewGeneration(review: content, profilePatch: patch)
        _ = try Review.saveGenerated(result.review,
                                           for: ReviewPeriod(start: start, end: start.addingTimeInterval(7 * 86_400), kind: .weekly),
                                           in: container.mainContext)

        let reloaded = ModelContext(container)
        #expect(try reloaded.fetch(FetchDescriptor<Review>()).count == 1)
        #expect(try reloaded.fetch(FetchDescriptor<ReflectionProfile>()).isEmpty)
    }
}
