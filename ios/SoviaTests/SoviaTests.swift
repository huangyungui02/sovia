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
        #expect(payload["perspectives"] as? [String] == ["systems_thinking", "stoicism", "behavioral_science"])
        #expect(payload["version"] as? Int == 1)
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
            perspectives: ["acceptance_commitment", "attachment_theory"], version: 1
        ))
        try container.mainContext.save()
        let saved = try #require(container.mainContext.fetch(FetchDescriptor<MentorPreferences>()).first)
        #expect(saved.configuration.styles == ["calm"])
        #expect(saved.configuration.approaches == ["clarify"])
        #expect(saved.configuration.perspectives == ["acceptance_commitment", "attachment_theory"])
    }

    @Test func mentorOptionsStayInSelectionOrderAtTheTop() {
        let configuration = MentorConfiguration(
            styles: [],
            approaches: ["challenge", "explore"],
            perspectives: [],
            version: 1
        )

        let orderedIDs = MentorDimension.approach
            .optionsPrioritizingSelection(in: configuration)
            .map(\.id)

        #expect(orderedIDs == ["challenge", "explore", "clarify", "advise"])
    }

    @Test func attachmentTheoryIsAvailableAsAPerspective() throws {
        let option = try #require(MentorDimension.perspective.options.first { $0.id == "attachment_theory" })
        #expect(option.title == String(localized: "Attachment Theory"))
    }

    @Test func legacyOnboardingDraftReceivesDefaultMentorConfiguration() throws {
        let data = Data(#"{"step":6,"selections":["","","","","",""],"notes":["","","","","",""],"customHelp":false}"#.utf8)
        let draft = try JSONDecoder().decode(OnboardingDraft.self, from: data)
        #expect(draft.step == 1)
        #expect(draft.selections.count == 1)
        #expect(draft.mentor == .defaultConfiguration)
    }

    @Test func sevenQuestionDraftMigratesToPurposeAndMentorSteps() throws {
        let data = Data(#"{"step":10,"selections":["life","focus","value","goal","change","challenge","Understand myself and feel heard"],"notes":["","","","","","",""]}"#.utf8)
        let draft = try JSONDecoder().decode(OnboardingDraft.self, from: data)
        #expect(draft.step == 4)
        #expect(draft.selections == [String(localized: "Understand myself better")])
    }

    @Test func onboardingPurposeUsesTheSixRequestedUniqueOptions() {
        #expect(OnboardingQuestion.all.count == 1)
        #expect(OnboardingQuestion.all.count + MentorDimension.allCases.count == 4)
        let options = OnboardingQuestion(kind: .purpose).options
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

        for (purpose, styles, approaches, perspectives) in expectations {
            var draft = OnboardingDraft()
            draft.toggleSelection(purpose)
            draft.applyRecommendedMentorConfiguration()
            #expect(draft.mentor.styles == styles)
            #expect(draft.mentor.approaches == approaches)
            #expect(draft.mentor.perspectives == perspectives)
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
        #expect(draft.mentor.perspectives == ["existentialism", "systems_thinking", "stoicism"])

        let restored = try JSONDecoder().decode(OnboardingDraft.self, from: JSONEncoder().encode(draft))
        #expect(restored.customizedMentorDimensions == [MentorDimension.style.rawValue])
    }

    @MainActor @Test func onboardingPurposeSupportsMultipleSelectionsWithoutWritingToProfile() throws {
        var draft = OnboardingDraft()
        draft.toggleSelection(String(localized: "Find direction in life"))
        draft.toggleSelection(String(localized: "Feel more at peace"))
        #expect(draft.selections.count == 2)
        let restored = try JSONDecoder().decode(OnboardingDraft.self, from: JSONEncoder().encode(draft))
        #expect(restored.selections == draft.selections)
        let date = Date(timeIntervalSince1970: 1_000)
        let profile = draft.makeProfile(at: date)
        #expect(profile.goals.isEmpty)
        #expect(profile.desiredChanges.isEmpty)
        #expect(profile.challenges.isEmpty)
        #expect(profile.onboardingAnswers.isEmpty)
        #expect(profile.onboardingCompletedAt == date)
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
                                 conversation: [ReflectionTurn(userMessage: "Private full dialogue", coachResponse: "A question")])
        let data = try JSONEncoder().encode(SessionMemoryContext(memory: memory))
        let context = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(context.keys) == ["title", "summary", "date"])
        #expect(context["summary"] as? String == memory.summary)
        #expect(!String(decoding: data, as: UTF8.self).contains("Private full dialogue"))
    }

    @MainActor @Test func profileContextIncludesGoalsWithoutTimeClassification() throws {
        let profile = ReflectionProfile()
        profile.goals = ["Create meaningful work"]
        let data = try JSONEncoder().encode(SessionProfileContext(profile: profile))
        let context = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(context["goals"] as? [String] == profile.goals)
        #expect(Set(context.keys) == ["about_me", "life_context", "current_focus", "values", "goals", "desired_changes", "tensions", "patterns", "strengths", "challenges"])
        #expect(context["onboarding_answers"] == nil)
    }

    @MainActor @Test func profileCanRemoveFocusAndReviseDesiredChanges() throws {
        let profile = OnboardingDraft().makeProfile()
        profile.currentFocus = ["Old situation", "Stability or freedom?"]
        profile.desiredChanges = ["Change jobs"]
        let patch = try JSONDecoder().decode(ProfilePatch.self, from: Data(#"{"current_focus_to_remove":["Old situation","Stability or freedom?"],"desired_changes_to_remove":["Change jobs"],"desired_changes_to_add":["Make room for rest"]}"#.utf8))
        #expect(patch.hasChanges)
        profile.apply(patch)
        #expect(profile.currentFocus.isEmpty)
        #expect(profile.desiredChanges == ["Make room for rest"])
        #expect(profile.onboardingAnswers.isEmpty)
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

    @MainActor @Test func removedBeliefDoesNotCreateAProfileUpdate() throws {
        let patch = try JSONDecoder().decode(ProfilePatch.self, from: Data(#"{"belief":"Old content"}"#.utf8))
        #expect(!patch.hasChanges)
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

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
        // Swift Testing Documentation
        // https://developer.apple.com/documentation/testing
    }

}
