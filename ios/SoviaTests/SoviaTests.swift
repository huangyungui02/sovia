//
//  SoviaTests.swift
//  SoviaTests
//
//  Created by Bruce Huang on 2026/9/11.
//

import AVFoundation
import Foundation
import SwiftData
import Testing
@testable import Sovia

struct SoviaTests {
    @Test func aiAccessPolicyMatchesTheFreeStarterRules() {
        #expect(AIAccessPolicy.decision(premiumState: .active, starterIsCompleted: true, isStartHere: false) == .allow)
        #expect(AIAccessPolicy.decision(premiumState: .inactive, starterIsCompleted: false, isStartHere: true) == .allow)
        #expect(AIAccessPolicy.decision(premiumState: .inactive, starterIsCompleted: false, isStartHere: false) == .showPaywall)
        #expect(AIAccessPolicy.decision(premiumState: .inactive, starterIsCompleted: true, isStartHere: true) == .showPaywall)
        #expect(AIAccessPolicy.decision(premiumState: .loading, starterIsCompleted: false, isStartHere: true) == .allow)
        #expect(AIAccessPolicy.decision(premiumState: .failed, starterIsCompleted: true, isStartHere: false) == .waitForSubscription)
    }

    @Test func starterCompletionStorePersistsTheFlag() throws {
        let store = InMemoryStarterAccessStore()
        #expect(try !store.isCompleted())
        try store.markCompleted()
        #expect(try store.isCompleted())
    }

    @Test func onlyTheBuiltInTemplateIsRecognizedAsStartHere() throws {
        let builtIn = try #require(SoviaTask.onboardingTasks().first)
        let sameTitle = SoviaTask(
            title: "Start Here",
            prompt: "A custom prompt",
            cadence: .oneTime
        )

        #expect(builtIn.isStartHere)
        #expect(!sameTitle.isStartHere)
        #expect(!builtIn.canReplace)
        #expect(sameTitle.canReplace)
        sameTitle.markCompleted(at: .now)
        #expect(!sameTitle.canReplace)
    }

    @MainActor @Test func taskReplacementRequestEncodesItsContext() throws {
        let request = ReplaceTaskRequest(
            currentTask: .init(title: "Work", description: "Explore work", prompt: "Discuss work"),
            previousTitles: ["Values"],
            profile: nil,
            memories: []
        )
        let data = try JSONEncoder().encode(request)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let current = try #require(json["current_task"] as? [String: String])
        #expect(current["title"] == "Work")
        #expect(json["previous_titles"] as? [String] == ["Values"])
    }

    @Test func actionDueDateUsesTheEndOfTheSelectedLocalDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let selectedDay = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 9, day: 20, hour: 6
        )))

        let dueDate = ActionItem.endOfDay(containing: selectedDay, calendar: calendar)
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: dueDate)

        #expect(components.year == 2026)
        #expect(components.month == 9)
        #expect(components.day == 20)
        #expect(components.hour == 23)
        #expect(components.minute == 59)
        #expect(components.second == 59)
    }

    @Test func actionRemainsPendingThroughItsDueDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 21, hour: 12)))
        let dueDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 24)))
        let dayAfterDue = try #require(calendar.date(byAdding: .day, value: 1, to: dueDay))
        let action = ActionItem(title: "Follow up", dueDate: dueDay, createdAt: today)

        #expect(action.isPending(on: today, asOf: today, calendar: calendar))
        #expect(action.isPending(on: dueDay, asOf: today, calendar: calendar))
        #expect(!action.isPending(on: dayAfterDue, asOf: today, calendar: calendar))

        action.markComplete(at: today)
        #expect(!action.isPending(on: dueDay, asOf: today, calendar: calendar))
    }

    @Test func actionDatesUseCalendarDayRelativeText() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 21, hour: 9)))
        let tonight = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 21, hour: 23, minute: 59)))
        let tomorrow = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 22, hour: 23, minute: 59)))
        let locale = Locale(identifier: "zh_CN")

        #expect(RelativeDayText.format(tonight, relativeTo: today, locale: locale, calendar: calendar) == "今天")
        #expect(RelativeDayText.format(tomorrow, relativeTo: today, locale: locale, calendar: calendar) == "明天")
    }

    @Test func onboardingCreatesInitialTasks() {
        let tasks = SoviaTask.onboardingTasks(on: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(tasks.map(\.cadence) == [.oneTime, .daily])
        #expect(tasks.map(\.displayTitle) == [
            String(localized: "Start Here"),
            String(localized: "Daily Reflection"),
        ])
        #expect(tasks[0].displayDescription == String(localized: "Talk about what matters most to you right now."))
        #expect(tasks[0].sessionPrompt == String(localized: "Begin with the user's onboarding memory about why they came to Sovia. Help them explore the situation, hopes, or tensions behind it and identify what feels most important to understand or change. Follow the most meaningful thread instead of covering every selected purpose. Ask one question at a time."))
        #expect(tasks[1].displayDescription == String(localized: "Reflect on what mattered today."))
    }

    @Test func generatedTaskKeepsItsDescriptionSeparateFromItsPrompt() {
        let task = SoviaTask(
            title: "重新理解这段关系",
            userDescription: "看看这段关系中反复出现的感受。",
            prompt: "帮助用户探索这段关系，一次只问一个问题。",
            cadence: .oneTime
        )

        #expect(task.displayDescription == task.userDescription)
        #expect(task.sessionPrompt == task.prompt)
    }

    @Test func taskCadenceMapsToItsMemoryCategory() {
        #expect(MemoryCategory.generatedBy(taskCadence: .oneTime) == .oneTimeTask)
        #expect(MemoryCategory.generatedBy(taskCadence: .daily) == .dailyReflection)
        #expect(MemoryCategory.generatedBy(taskCadence: nil) == .chat)
        #expect(MemoryCategory.generatedBy(taskCadence: nil, isDailyReflection: true) == .dailyReflection)
    }

    @Test func removedTaskCadencesAreUnsupported() {
        let task = SoviaTask(title: "Legacy", prompt: "Reflect", cadence: .daily)

        for cadence in ["weekly", "monthly", "yearly"] {
            task.cadenceRawValue = cadence
            #expect(!task.hasSupportedCadence)
        }
    }

    @Test func unfinishedOneTimeTaskAppearsOnlyTodayEvenIfCreatedLater() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 20)))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let task = SoviaTask(title: "从这里开始", prompt: "开始", cadence: .oneTime, createdAt: tomorrow)

        #expect(task.occurs(on: today, today: today, calendar: calendar))
        #expect(!task.occurs(on: tomorrow, today: today, calendar: calendar))
    }

    @Test func completedOneTimeTaskNoLongerAppears() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let completedDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 20, hour: 12)))
        let nextDay = try #require(calendar.date(byAdding: .day, value: 1, to: completedDay))
        let task = SoviaTask(title: "从这里开始", prompt: "开始", cadence: .oneTime)
        task.markCompleted(at: completedDay)

        #expect(!task.occurs(on: completedDay, today: completedDay, calendar: calendar))
        #expect(!task.occurs(on: nextDay, today: nextDay, calendar: calendar))
    }

    @Test func dailyTaskBeginsOnItsCreationDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let firstDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 20, hour: 12)))
        let previousDay = try #require(calendar.date(byAdding: .day, value: -1, to: firstDay))
        let task = SoviaTask(title: "每日反思", prompt: "回顾今天", cadence: .daily, createdAt: firstDay)

        #expect(!task.occurs(on: previousDay, today: firstDay, calendar: calendar))
        #expect(task.occurs(on: firstDay, today: firstDay, calendar: calendar))
    }

    @Test func sessionSummaryDecodesWithOnlyMemoryContent() throws {
        let data = Data(#"{"memory":{"title":"I value agency","summary":"Agency matters."},"actions":[],"profile_patch":{}}"#.utf8)
        let summary = try JSONDecoder().decode(SessionSummary.self, from: data)
        #expect(summary.memory.title == "I value agency")
        #expect(summary.memory.summary == "Agency matters.")
        #expect(summary.actions.isEmpty)
    }

    @Test func mentorContextEncodesStableIdentifiers() throws {
        let context = SessionMentorContext(configuration: .defaultConfiguration)
        let data = try JSONEncoder().encode(context)
        let payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(payload["styles"] as? [String] == ["warm", "direct", "candid"])
        #expect(payload["approaches"] as? [String] == ["explore", "challenge"])
        #expect(payload["lenses"] as? [String] == ["systems_thinking", "stoicism", "behavioral_science"])
        #expect(Set(payload.keys) == ["styles", "approaches", "lenses"])
    }

    @Test func sessionRequestIncludesCompleteContext() throws {
        let request = SessionMessageRequest(
            messages: [.init(role: "user", content: "Help me decide")],
            profile: nil,
            mentor: SessionMentorContext(configuration: .defaultConfiguration),
            actions: [],
            memories: [],
            dailyReflection: nil
        )
        let data = try JSONEncoder().encode(request)
        let payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(payload.keys) == ["messages", "mentor", "actions", "memories"])
        let messages = try #require(payload["messages"] as? [[String: String]])
        #expect(messages == [["role": "user", "content": "Help me decide"]])
    }

    @Test func sessionRequestUsesGenericTaskContract() throws {
        let task = SoviaTask(
            title: "Start Here",
            prompt: "Explore who I am",
            cadence: .oneTime
        )
        let request = SessionMessageRequest(
            messages: [.init(role: "user", content: "Start")],
            profile: nil,
            mentor: SessionMentorContext(configuration: .defaultConfiguration),
            actions: [],
            memories: [],
            dailyReflection: nil,
            taskContext: SessionTaskContext(task: task)
        )
        let data = try JSONEncoder().encode(request)
        let payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let taskPayload = try #require(payload["task"] as? [String: Any])

        #expect(Set(payload.keys) == ["messages", "mentor", "actions", "memories", "task"])
        #expect(taskPayload["title"] as? String == "Start Here")
        #expect(taskPayload["cadence"] as? String == "oneTime")
    }

    @Test func conversationMessagesPreserveAssistantTextExactly() {
        let turns = [
            ChatTurn(userMessage: "First", coachResponse: "Response with trailing space \n\n")
        ]

        let messages = SessionConversationMessage.conversation(turns, appending: "Second")

        #expect(messages == [
            .init(role: "user", content: "First"),
            .init(role: "assistant", content: "Response with trailing space \n\n"),
            .init(role: "user", content: "Second"),
        ])
    }

    @Test func taskMemoryRemovesOnlyItsInitialUserPrompt() {
        let turns = [
            ChatTurn(userMessage: "Internal task prompt", coachResponse: "How are you today?"),
            ChatTurn(userMessage: "A little uncertain", coachResponse: "What feels uncertain?"),
        ]

        let savedTurns = turns.removingInitialUserPrompt()

        #expect(savedTurns == [
            ChatTurn(userMessage: nil, coachResponse: "How are you today?"),
            ChatTurn(userMessage: "A little uncertain", coachResponse: "What feels uncertain?"),
        ])
    }

}
