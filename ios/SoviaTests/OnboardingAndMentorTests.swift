import AVFoundation
import Foundation
import SwiftData
import Testing
@testable import Sovia

struct OnboardingAndMentorTests {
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

}
