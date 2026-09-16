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
