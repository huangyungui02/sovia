//
//  SoviaTests.swift
//  SoviaTests
//
//  Created by Bruce Huang on 2026/9/11.
//

import Foundation
import Testing
@testable import Sovia

struct SoviaTests {

    @Test func sessionSummaryDecodesWithOnlyMemoryContent() throws {
        let data = Data(#"{"memory":{"title":"I value agency","summary":"Agency matters.","category":"Self"},"actions":[],"profile_patch":{}}"#.utf8)
        let summary = try JSONDecoder().decode(SessionSummary.self, from: data)
        #expect(summary.memory.title == "I value agency")
        #expect(summary.memory.summary == "Agency matters.")
        #expect(summary.memory.category == .selfReflection)
        #expect(summary.actions.isEmpty)
    }

    @MainActor @Test func actionContextSelectsNearestActiveAndLocalDayEvents() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let now = try #require(ISO8601DateFormatter().date(from: "2026-09-17T00:30:00+08:00"))
        let today = calendar.startOfDay(for: now)
        let yesterday = today.addingTimeInterval(-60)
        let active = (1...4).map {
            ActionItem(title: "Active \($0)", dueDate: now.addingTimeInterval(Double($0) * 3600))
        }
        let completed = (1...4).map {
            ActionItem(title: "Completed \($0)", dueDate: yesterday, isComplete: true, completedAt: today)
        }
        let paused = ActionItem(title: "Paused today", dueDate: today)
        let cancelled = ActionItem(title: "Cancelled today", dueDate: yesterday, isAbandoned: true,
                                   cancellationReason: "Plans changed", abandonedAt: today)
        let excluded = [
            ActionItem(title: "Paused yesterday", dueDate: yesterday),
            ActionItem(title: "Completed yesterday", dueDate: today, isComplete: true, completedAt: yesterday),
            ActionItem(title: "Cancelled yesterday", dueDate: today, isAbandoned: true,
                       cancellationReason: "Old plans", abandonedAt: yesterday),
        ]
        let context = SessionActionContext.select(
            from: Array(active.reversed()) + completed + [paused, cancelled] + excluded,
            at: now, calendar: calendar
        )
        #expect(context.prefix(3).map(\.title) == ["Active 1", "Active 2", "Active 3"])
        #expect(Set(context.map(\.title)) == Set(active.prefix(3).map(\.title) + completed.map(\.title) + [paused.title, cancelled.title]))
        #expect(context.count == 9)
        #expect(context.first { $0.title == paused.title }?.status == "paused")
        #expect(context.first { $0.title == cancelled.title }?.cancellationReason == "Plans changed")
    }

    @MainActor @Test func memoryContextExcludesSavedConversation() throws {
        let memory = MemoryEntry(date: .now, title: "An insight", summary: "A concise summary",
                                 category: .connection,
                                 conversation: [ReflectionTurn(userMessage: "Private full dialogue", coachResponse: "A question")])
        let data = try JSONEncoder().encode(SessionMemoryContext(memory: memory))
        let context = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(context.keys) == ["title", "summary", "date", "category"])
        #expect(context["summary"] as? String == memory.summary)
        #expect(context["category"] as? String == "Connection")
        #expect(!String(decoding: data, as: UTF8.self).contains("Private full dialogue"))
    }

    @MainActor @Test func profileContextIncludesGoalsWithoutTimeClassification() throws {
        let profile = ReflectionProfile()
        profile.goals = ["Create meaningful work"]
        let data = try JSONEncoder().encode(SessionProfileContext(profile: profile))
        let context = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(context["goals"] as? [String] == profile.goals)
        #expect(Set(context.keys) == [
            "biography", "chapter", "chapter_detail", "matters", "goals",
            "patterns", "strengths", "challenges", "tensions"
        ])
    }

    @MainActor @Test func removedBeliefDoesNotCreateAProfileUpdate() throws {
        let patch = try JSONDecoder().decode(ProfilePatch.self, from: Data(#"{"belief":"Old content"}"#.utf8))
        #expect(!patch.hasChanges)
    }

    @MainActor @Test func emptyRecognitionResultPreservesWords() {
        let speech = SpeechInput()
        speech.applyRecognitionText("今天我想聊聊自己的选择。")
        speech.applyRecognitionText("")
        speech.applyRecognitionText("  \n")
        #expect(speech.transcript == "今天我想聊聊自己的选择。")
    }

    @MainActor @Test func stoppingAndCleanupPreserveEditableWords() {
        let speech = SpeechInput()
        speech.applyRecognitionText("Something that mattered today.")
        speech.finish()
        speech.cancel()
        #expect(speech.transcript == "Something that mattered today.")
        speech.transcript = "My edited thoughts."
        speech.cancel()
        #expect(speech.transcript == "My edited thoughts.")
        #expect(!speech.isBusy)
    }

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
        // Swift Testing Documentation
        // https://developer.apple.com/documentation/testing
    }

}
