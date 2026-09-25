import AVFoundation
import Foundation
import SwiftData
import Testing
@testable import Sovia

struct ContextAndSpeechTests {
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
