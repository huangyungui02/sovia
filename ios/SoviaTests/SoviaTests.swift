//
//  SoviaTests.swift
//  SoviaTests
//
//  Created by Bruce Huang on 2026/9/11.
//

import AVFoundation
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
