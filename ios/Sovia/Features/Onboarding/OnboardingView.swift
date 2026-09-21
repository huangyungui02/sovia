import SwiftData
import SwiftUI

struct OnboardingMemoryContent: Equatable {
    let title: String
    let summary: String
}

enum OnboardingPurpose {
    static var title: String {
        String(localized: "What would you like Sovia to help you with?")
    }

    static var options: [String] {
        let values: [String.LocalizationValue] = [
            "Understand myself better",
            "Find direction in life",
            "Make better decisions",
            "Work through something difficult",
            "Feel more at peace",
            "Turn insight into action",
        ]
        return values.map { String(localized: $0) }
    }

    static func initialMemoryContent(
        for selections: [String],
        bundle: Bundle = .main
    ) -> OnboardingMemoryContent? {
        guard let lastSelection = selections.last else { return nil }

        let title = localizedString(
            "Why I Came to Sovia",
            defaultValue: "Why I Came to Sovia",
            bundle: bundle
        )
        let summary: String

        switch selections.count {
        case 1:
            let format = localizedString(
                "onboarding-initial-memory-single-summary",
                defaultValue: "I came to Sovia to %@.",
                bundle: bundle
            )
            summary = String(format: format, locale: .current, lastSelection)
        case 2:
            let format = localizedString(
                "onboarding-initial-memory-two-item-summary",
                defaultValue: "I came to Sovia to %@ and %@.",
                bundle: bundle
            )
            summary = String(format: format, locale: .current, selections[0], lastSelection)
        default:
            let separator = localizedString(
                "onboarding-purpose-list-separator",
                defaultValue: ", ",
                bundle: bundle
            )
            let precedingSelections = selections.dropLast().joined(separator: separator)
            let format = localizedString(
                "onboarding-initial-memory-multiple-item-summary",
                defaultValue: "I came to Sovia to %@, and %@.",
                bundle: bundle
            )
            summary = String(format: format, locale: .current, precedingSelections, lastSelection)
        }

        return OnboardingMemoryContent(title: title, summary: summary)
    }

    private static func localizedString(
        _ key: StaticString,
        defaultValue: String.LocalizationValue,
        bundle: Bundle
    ) -> String {
        String(localized: key, defaultValue: defaultValue, bundle: bundle)
    }
}

struct OnboardingDraft: Codable, Equatable {
    var step = 0
    var selections: [String] = []
    var mentor = MentorConfiguration.defaultConfiguration
    var customizedMentorDimensions: Set<String> = []

    var purposeOptionsPrioritizingSelections: [String] {
        let options = OnboardingPurpose.options
        let selected = Set(selections)
        return selections.filter { options.contains($0) }
            + options.filter { !selected.contains($0) }
    }

    mutating func toggleSelection(_ selection: String) {
        if let index = selections.firstIndex(of: selection) {
            selections.remove(at: index)
        } else {
            selections.append(selection)
        }
    }

    mutating func applyRecommendedMentorConfiguration() {
        guard let primaryPurpose = selections.first,
              let recommendation = Self.mentorRecommendation(for: primaryPurpose) else { return }

        for dimension in MentorDimension.allCases
        where !customizedMentorDimensions.contains(dimension.rawValue) {
            dimension.setSelections(
                dimension.selections(in: recommendation),
                in: &mentor
            )
        }
    }

    mutating func markMentorDimensionCustomized(_ dimension: MentorDimension) {
        customizedMentorDimensions.insert(dimension.rawValue)
    }

    static func mentorRecommendation(for purpose: String) -> MentorConfiguration? {
        let styles: [String]
        let approaches: [String]
        let perspectives: [String]

        switch purpose {
        case String(localized: "Understand myself better"):
            styles = ["warm", "candid"]
            approaches = ["explore", "clarify"]
            perspectives = ["existentialism", "behavioral_science", "attachment_theory"]
        case String(localized: "Find direction in life"):
            styles = ["calm", "direct"]
            approaches = ["explore", "advise"]
            perspectives = ["existentialism", "systems_thinking", "stoicism"]
        case String(localized: "Make better decisions"):
            styles = ["direct", "candid"]
            approaches = ["advise", "challenge"]
            perspectives = ["systems_thinking", "stoicism", "behavioral_science"]
        case String(localized: "Work through something difficult"):
            styles = ["warm", "calm"]
            approaches = ["explore", "clarify"]
            perspectives = ["acceptance_commitment", "systems_thinking", "stoicism"]
        case String(localized: "Feel more at peace"):
            styles = ["warm", "calm"]
            approaches = ["clarify", "advise"]
            perspectives = ["acceptance_commitment", "stoicism"]
        case String(localized: "Turn insight into action"):
            styles = ["direct", "candid"]
            approaches = ["advise", "challenge"]
            perspectives = ["behavioral_science", "acceptance_commitment", "systems_thinking"]
        default:
            return nil
        }

        return MentorConfiguration(
            styles: styles,
            approaches: approaches,
            perspectives: perspectives
        )
    }
}

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("onboardingQuestionDraft") private var savedDraft = ""
    @State private var draft = OnboardingDraft()
    @State private var saveError: String?
    let onComplete: () -> Void

    private var totalSteps: Int { 1 + MentorDimension.allCases.count }
    private var isLastQuestion: Bool { draft.step == totalSteps - 1 }
    private var isPurposeQuestion: Bool { draft.step == 0 }
    private var canContinue: Bool {
        !isPurposeQuestion || !draft.selections.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ProgressView(value: Double(min(draft.step + 1, totalSteps)), total: Double(totalSteps))
                        .accessibilityLabel("Onboarding progress")
                    if isPurposeQuestion {
                        purposeQuestion
                    } else {
                        mentorQuestion
                    }
                }
                .padding(28)
            }
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle("Customize Sovia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if draft.step > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            draft.step -= 1
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        .accessibilityLabel("Back")
                    }
                }
            }
            .task {
                if let data = savedDraft.data(using: .utf8),
                   var restored = try? JSONDecoder().decode(OnboardingDraft.self, from: data) {
                    restored.step = min(max(restored.step, 0), totalSteps - 1)
                    draft = restored
                }
            }
            .onChange(of: draft) { _, value in
                if let data = try? JSONEncoder().encode(value) {
                    savedDraft = String(decoding: data, as: UTF8.self)
                }
            }
        }
    }

    private var purposeQuestion: some View {
        let selected = Set(draft.selections)
        let orderedOptions = draft.purposeOptionsPrioritizingSelections
        return VStack(alignment: .leading, spacing: 24) {
            Text(OnboardingPurpose.title)
                .font(.system(.title, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 10) {
                ForEach(orderedOptions, id: \.self) { option in
                    let isSelected = selected.contains(option)
                    Button {
                        draft.toggleSelection(option)
                    } label: {
                        HStack(spacing: 14) {
                            Text(option).frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        }
                        .font(.body)
                        .padding(16)
                        .foregroundStyle(.primary)
                        .background(.primary.opacity(isSelected ? 0.09 : 0.03), in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .animation(.snappy, value: draft.selections)
        }
        .id(draft.step)
    }

    private var mentorQuestion: some View {
        let index = draft.step - 1
        let dimension = MentorDimension.allCases[index]
        return MentorChoiceView(
            dimension: dimension,
            configuration: Binding(
                get: { draft.mentor },
                set: { configuration in
                    draft.mentor = configuration
                    draft.markMentorDimensionCustomized(dimension)
                }
            )
        )
        .id(draft.step)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if let saveError {
                Text(saveError).font(.caption).foregroundStyle(.secondary)
            }
            Button {
                if isLastQuestion {
                    complete()
                } else {
                    if isPurposeQuestion {
                        draft.applyRecommendedMentorConfiguration()
                    }
                    draft.step += 1
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.right")
                    Text("Continue")
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(!canContinue)
            .accessibilityIdentifier("onboarding.continue")
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .background(.background)
    }

    private func complete() {
        let profile = ReflectionProfile()
        let mentorPreferences = MentorPreferences(configuration: draft.mentor)
        let initialMemory = OnboardingPurpose.initialMemoryContent(for: draft.selections).map {
            MemoryEntry(date: .now, title: $0.title, summary: $0.summary, category: .onboarding)
        }
        let initialTasks = SoviaTask.onboardingTasks()
        modelContext.insert(profile)
        modelContext.insert(mentorPreferences)
        if let initialMemory {
            modelContext.insert(initialMemory)
        }
        initialTasks.forEach(modelContext.insert)
        do {
            try modelContext.save()
            savedDraft = ""
            onComplete()
        } catch {
            modelContext.delete(profile)
            modelContext.delete(mentorPreferences)
            if let initialMemory {
                modelContext.delete(initialMemory)
            }
            initialTasks.forEach(modelContext.delete)
            saveError = String(localized: "Your Sovia setup couldn't be saved. Please try again.")
        }
    }
}

#if DEBUG
#Preview {
    OnboardingView(onComplete: {})
        .modelContainer(PreviewData.makeModelContainer())
}
#endif
