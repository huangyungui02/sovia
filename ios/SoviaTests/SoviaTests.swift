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

    @MainActor @Test func mentorPreferencesCanBeChangedAndPersisted() throws {
        let container = try ModelContainer(
            for: MentorPreferences.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let preferences = MentorPreferences()
        container.mainContext.insert(preferences)
        preferences.apply(MentorConfiguration(
            styles: ["calm"], approaches: ["clarify"],
            lenses: ["acceptance_commitment", "attachment_theory"]
        ))
        try container.mainContext.save()
        let saved = try #require(container.mainContext.fetch(FetchDescriptor<MentorPreferences>()).first)
        #expect(saved.configuration.styles == ["calm"])
        #expect(saved.configuration.approaches == ["clarify"])
        #expect(saved.configuration.lenses == ["acceptance_commitment", "attachment_theory"])
    }

    @Test func mentorOptionsStayInSelectionOrderAtTheTop() {
        let configuration = MentorConfiguration(
            styles: [],
            approaches: ["challenge", "explore"],
            lenses: []
        )

        let orderedIDs = MentorDimension.approach
            .optionsPrioritizingSelection(in: configuration)
            .map(\.id)

        #expect(orderedIDs == ["challenge", "explore", "clarify", "advise"])
    }

    @Test func attachmentTheoryIsAvailableAsALens() throws {
        let option = try #require(MentorDimension.lens.options.first { $0.id == "attachment_theory" })
        #expect(option.title == String(localized: "Attachment Theory"))
    }

    @Test func onboardingPurposeUsesTheSixRequestedUniqueOptions() {
        #expect(1 + MentorDimension.allCases.count == 4)
        let options = OnboardingPurpose.options
        #expect(options.count == 6)
        #expect(Set(options).count == options.count)
    }

    @Test func onboardingPurposeOptionsStayInSelectionOrderAtTheTop() throws {
        var draft = OnboardingDraft()
        let first = String(localized: "Feel more at peace")
        let second = String(localized: "Understand myself better")
        draft.toggleSelection(first)
        draft.toggleSelection(second)

        #expect(Array(draft.purposeOptionsPrioritizingSelections.prefix(2)) == [first, second])

        let restored = try JSONDecoder().decode(OnboardingDraft.self, from: JSONEncoder().encode(draft))
        #expect(restored.selections == [first, second])
        #expect(Array(restored.purposeOptionsPrioritizingSelections.prefix(2)) == [first, second])
    }

    @Test func onboardingPrimaryPurposeRecommendsMentorDefaults() throws {
        let expectations: [(String, [String], [String], [String])] = [
            (String(localized: "Understand myself better"), ["warm", "candid"], ["explore", "clarify"], ["existentialism", "behavioral_science", "attachment_theory"]),
            (String(localized: "Find direction in life"), ["calm", "direct"], ["explore", "advise"], ["existentialism", "systems_thinking", "stoicism"]),
            (String(localized: "Make better decisions"), ["direct", "candid"], ["advise", "challenge"], ["systems_thinking", "stoicism", "behavioral_science"]),
            (String(localized: "Work through something difficult"), ["warm", "calm"], ["explore", "clarify"], ["acceptance_commitment", "systems_thinking", "stoicism"]),
            (String(localized: "Feel more at peace"), ["warm", "calm"], ["clarify", "advise"], ["acceptance_commitment", "stoicism"]),
            (String(localized: "Turn insight into action"), ["direct", "candid"], ["advise", "challenge"], ["behavioral_science", "acceptance_commitment", "systems_thinking"]),
        ]

        for (purpose, styles, approaches, lenses) in expectations {
            var draft = OnboardingDraft()
            draft.toggleSelection(purpose)
            draft.applyRecommendedMentorConfiguration()
            #expect(draft.mentor.styles == styles)
            #expect(draft.mentor.approaches == approaches)
            #expect(draft.mentor.lenses == lenses)
        }
    }

    @Test func onboardingRecommendationUsesFirstPurposeAndPreservesCustomizedDimensions() throws {
        var draft = OnboardingDraft()
        draft.toggleSelection(String(localized: "Understand myself better"))
        draft.toggleSelection(String(localized: "Find direction in life"))
        draft.applyRecommendedMentorConfiguration()
        #expect(draft.mentor.styles == ["warm", "candid"])

        draft.mentor.styles = ["playful"]
        draft.markMentorDimensionCustomized(.style)
        draft.toggleSelection(String(localized: "Understand myself better"))
        draft.applyRecommendedMentorConfiguration()

        #expect(draft.mentor.styles == ["playful"])
        #expect(draft.mentor.approaches == ["explore", "advise"])
        #expect(draft.mentor.lenses == ["existentialism", "systems_thinking", "stoicism"])

        let restored = try JSONDecoder().decode(OnboardingDraft.self, from: JSONEncoder().encode(draft))
        #expect(restored.customizedMentorDimensions == [MentorDimension.style.rawValue])
    }

    @Test func onboardingPurposeSupportsMultipleSelections() throws {
        var draft = OnboardingDraft()
        draft.toggleSelection(String(localized: "Find direction in life"))
        draft.toggleSelection(String(localized: "Feel more at peace"))
        #expect(draft.selections.count == 2)
        let restored = try JSONDecoder().decode(OnboardingDraft.self, from: JSONEncoder().encode(draft))
        #expect(restored.selections == draft.selections)
    }

    @Test func onboardingInitialMemoryUsesAllSelectedPurposesInEnglish() throws {
        let bundle = try localizedBundle(for: "en")
        let content = try #require(OnboardingPurpose.initialMemoryContent(
            for: [
                "understand myself better",
                "find direction in life",
                "make better decisions",
            ],
            bundle: bundle
        ))

        #expect(content.title == "Why I Came to Sovia")
        #expect(content.summary == "I came to Sovia to understand myself better, find direction in life, and make better decisions.")
    }

    @Test func onboardingInitialMemoryUsesAllSelectedPurposesInChinese() throws {
        let bundle = try localizedBundle(for: "zh-Hans")
        let content = try #require(OnboardingPurpose.initialMemoryContent(
            for: [
                "更好地理解自己",
                "找到自己的方向",
                "做出更好的选择",
            ],
            bundle: bundle
        ))

        #expect(content.title == "我为什么来到 Sovia")
        #expect(content.summary == "我来到 Sovia，是想更好地理解自己、找到自己的方向，也希望做出更好的选择。")
    }

    @Test func onboardingInitialMemoryRequiresAPurpose() {
        #expect(OnboardingPurpose.initialMemoryContent(for: []) == nil)
    }

    private func localizedBundle(for language: String) throws -> Bundle {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @MainActor @Test func memoryContextExcludesSavedConversation() throws {
        let memory = MemoryEntry(date: .now, title: "An insight", summary: "A concise summary",
                                 conversation: [ChatTurn(userMessage: "Private full dialogue", coachResponse: "A question")],
                                 category: .chat)
        let data = try JSONEncoder().encode(SessionMemoryContext(memory: memory))
        let context = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(context.keys) == ["title", "summary", "date"])
        #expect(context["summary"] as? String == memory.summary)
        #expect(!String(decoding: data, as: UTF8.self).contains("Private full dialogue"))
    }

    @MainActor @Test func conversationMemoryContextLoadsLatestFiveSummaries() throws {
        let container = try ModelContainer(
            for: MemoryEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        for index in 1...7 {
            context.insert(MemoryEntry(
                date: now.addingTimeInterval(-Double(index)),
                title: "Memory \(index)",
                summary: "Summary \(index)",
                category: .chat
            ))
        }
        try context.save()

        let memories = try SessionMemoryContext.latest(in: context)

        #expect(memories.map(\.title) == (1...5).map { "Memory \($0)" })
        #expect(memories.map(\.summary) == (1...5).map { "Summary \($0)" })
    }

    @MainActor @Test func profileContextIncludesGoalsWithoutTimeClassification() throws {
        let profile = ReflectionProfile()
        profile.goals = ["Create meaningful work"]
        let data = try JSONEncoder().encode(SessionProfileContext(profile: profile))
        let context = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(context["goals"] as? [String] == profile.goals)
        #expect(Set(context.keys) == ["about_me", "life_context", "current_focus", "values", "goals", "desired_changes", "tensions", "patterns", "strengths", "challenges"])
    }

    @MainActor @Test func profileCanRemoveFocusAndReviseDesiredChanges() throws {
        let profile = ReflectionProfile()
        profile.currentFocus = ["Old situation", "Stability or freedom?"]
        profile.desiredChanges = ["Change jobs"]
        let patch = try JSONDecoder().decode(ProfilePatch.self, from: Data(#"{"current_focus_to_remove":["Old situation","Stability or freedom?"],"desired_changes_to_remove":["Change jobs"],"desired_changes_to_add":["Make room for rest"]}"#.utf8))
        #expect(patch.hasChanges)
        profile.apply(patch)
        #expect(profile.currentFocus.isEmpty)
        #expect(profile.desiredChanges == ["Make room for rest"])
    }

    @MainActor @Test func editableProfileSurvivesSaving() throws {
        let container = try ModelContainer(for: ReflectionProfile.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let profile = ReflectionProfile(aboutMe: "Designer", lifeContext: "A transition\nMoving home", values: ["Autonomy"], goals: ["Build a product"], strengths: ["Design experience"], challenges: ["Limited savings"], tensions: ["Freedom and security"])
        context.insert(profile)
        try context.save()
        let saved = try #require(context.fetch(FetchDescriptor<ReflectionProfile>()).first)
        #expect(saved.aboutMe == "Designer")
        #expect(saved.lifeContext == "A transition\nMoving home")
        #expect(saved.strengths == ["Design experience"])
        #expect(saved.challenges == ["Limited savings"])
        saved.lifeContext = "Working independently"
        let patch = try JSONDecoder().decode(ProfilePatch.self, from: Data(#"{"values_to_remove":["Autonomy"],"strengths_to_remove":["Design experience"],"strengths_to_add":["Research experience"],"challenges_to_remove":["Limited savings"],"about_me":""}"#.utf8))
        saved.apply(patch)
        try context.save()
        #expect(saved.aboutMe.isEmpty)
        #expect(saved.lifeContext == "Working independently")
        #expect(saved.values.isEmpty && saved.challenges.isEmpty)
        #expect(saved.strengths == ["Research experience"])
        #expect(saved.goals == ["Build a product"])
    }

    @MainActor @Test func finalRecognitionRemainsHiddenUntilCleanup() {
        let speech = SpeechInput()
        speech.appendFinalRecognitionText("今天有点累。")
        speech.appendFinalRecognitionText("我想休息一下。")
        #expect(speech.transcript.isEmpty)
        speech.cancel()
        #expect(speech.transcript == "今天有点累。我想休息一下。")
        #expect(!speech.isBusy)
    }

    @MainActor @Test func emptyFinalResultsPreserveWords() {
        let speech = SpeechInput()
        speech.appendFinalRecognitionText("今天我想聊聊自己的选择。")
        speech.appendFinalRecognitionText("")
        speech.appendFinalRecognitionText("  \n")
        speech.cancel()
        #expect(speech.transcript == "今天我想聊聊自己的选择。")
    }

    @MainActor @Test func repeatedFinalUtterancesArePreserved() {
        let speech = SpeechInput()
        speech.appendFinalRecognitionText("慢慢来。")
        speech.appendFinalRecognitionText("慢慢来。")
        speech.cancel()
        #expect(speech.transcript == "慢慢来。慢慢来。")
    }

    @MainActor @Test func finalSpacingAndPunctuationArePreserved() {
        let speech = SpeechInput()
        speech.appendFinalRecognitionText("I need a break,")
        speech.appendFinalRecognitionText(" then I can continue.")
        speech.cancel()
        #expect(speech.transcript == "I need a break, then I can continue.")
    }

    @MainActor @Test func repeatedCleanupPreservesEditedWords() {
        let speech = SpeechInput()
        speech.appendFinalRecognitionText("Something that mattered today.")
        speech.cancel()
        speech.transcript = "My edited thoughts."
        speech.finish()
        speech.cancel()
        #expect(speech.transcript == "My edited thoughts.")
        #expect(!speech.isBusy)
    }

    @Test func waveformLevelTracksMicrophoneVolumeAndSilence() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1_024))
        #expect(VoiceMeter.level(in: buffer) == 0)
        buffer.frameLength = 1_024
        let samples = try #require(buffer.floatChannelData)
        for frame in 0..<1_024 { samples[0][frame] = 0 }
        #expect(VoiceMeter.level(in: buffer) == 0)
        for frame in 0..<1_024 { samples[0][frame] = 0.01 }
        let quiet = VoiceMeter.level(in: buffer)
        for frame in 0..<1_024 { samples[0][frame] = 0.25 }
        let loud = VoiceMeter.level(in: buffer)
        #expect(quiet > 0)
        #expect(loud > quiet)
        #expect(loud <= 1)
    }

    @Test func microphoneAudioIsConvertedToTranscriberFormat() throws {
        let inputFormat = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
        let outputFormat = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let converter = try SpeechAudioConverter(from: inputFormat, to: outputFormat)
        let input = try #require(AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: 4_800))
        input.frameLength = 4_800
        let channels = try #require(input.floatChannelData)
        for channel in 0..<2 {
            for frame in 0..<4_800 { channels[channel][frame] = 0.25 }
        }
        let output = try converter.convert(input)
        #expect(output.format == outputFormat)
        #expect(output.frameLength > 0)
        #expect(output.frameLength <= 1_600)
        let samples = try #require(output.floatChannelData)
        #expect(abs(samples[0][Int(output.frameLength) - 1] - 0.25) < 0.01)
        // Consecutive tap buffers use distinct storage, so queued audio cannot be overwritten.
        let next = try converter.convert(input)
        #expect(next !== output)
        #expect(next.frameLength > 0)
    }

}
