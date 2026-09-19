import SwiftData
import SwiftUI

enum OnboardingQuestionKind: Int, CaseIterable {
    case purpose
}

struct OnboardingQuestion {
    let kind: OnboardingQuestionKind

    static let all = OnboardingQuestionKind.allCases.map(Self.init)

    var title: String {
        String(localized: "What would you like Sovia to help you with?")
    }

    var options: [String] {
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
}

struct OnboardingDraft: Codable, Equatable {
    var step = 0
    var selections: [String] = []
    var mentor = MentorConfiguration.defaultConfiguration
    var version = 2

    private enum CodingKeys: String, CodingKey {
        case step, selections, mentor, version
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let savedSelections = try container.decodeIfPresent([String].self, forKey: .selections) ?? []
        let savedStep = try container.decodeIfPresent(Int.self, forKey: .step) ?? 0
        let savedVersion = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        let validOptions = OnboardingQuestion(kind: .purpose).options

        if savedVersion >= 2 {
            selections = savedSelections.filter { validOptions.contains($0) }
            step = savedStep
        } else {
            let legacySelection: String
            if savedSelections.count >= 7 {
                legacySelection = savedSelections[6]
                step = savedStep <= 6 ? 0 : savedStep - 6
            } else if savedSelections.count == 6 {
                legacySelection = savedSelections[5]
                step = savedStep <= 5 ? 0 : savedStep - 5
            } else if savedSelections.count == 4 {
                legacySelection = savedSelections[3]
                step = savedStep <= 3 ? 0 : savedStep - 3
            } else {
                legacySelection = savedSelections.first ?? ""
                step = savedStep
            }
            selections = Self.migratedPurpose(legacySelection).map { [$0] } ?? []
        }
        mentor = try container.decodeIfPresent(MentorConfiguration.self, forKey: .mentor) ?? .defaultConfiguration
        version = 2
    }

    private static func migratedPurpose(_ selection: String) -> String? {
        let mapping: [String: String] = [
            String(localized: "Understand myself and feel heard"): String(localized: "Understand myself better"),
            String(localized: "Find direction and priorities"): String(localized: "Find direction in life"),
            String(localized: "Make a decision"): String(localized: "Make better decisions"),
            String(localized: "Work through emotions or relationships"): String(localized: "Work through something difficult"),
            String(localized: "Turn insight into action"): String(localized: "Turn insight into action"),
        ]
        return mapping[selection]
    }

    var purposeOptionsPrioritizingSelections: [String] {
        let options = OnboardingQuestion(kind: .purpose).options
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

    @MainActor
    func makeProfile(at date: Date = .now) -> ReflectionProfile {
        let profile = ReflectionProfile()
        profile.onboardingCompletedAt = date
        return profile
    }

    func makeMentorPreferences() -> MentorPreferences {
        MentorPreferences(configuration: mentor)
    }
}

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("onboardingQuestionDraft") private var savedDraft = ""
    @State private var draft = OnboardingDraft()
    @State private var saveError: String?
    let onComplete: () -> Void

    private let profileQuestionCount = OnboardingQuestion.all.count
    private var totalSteps: Int { profileQuestionCount + MentorDimension.allCases.count }
    private var isLastQuestion: Bool { draft.step == totalSteps - 1 }
    private var isProfileQuestion: Bool { draft.step < profileQuestionCount }
    private var canContinue: Bool {
        !isProfileQuestion || !draft.selections.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ProgressView(value: Double(min(draft.step + 1, totalSteps)), total: Double(totalSteps))
                        .accessibilityLabel("Onboarding progress")
                    if isProfileQuestion {
                        question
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

    private var question: some View {
        let question = OnboardingQuestion.all[draft.step]
        let selected = Set(draft.selections)
        let orderedOptions = draft.purposeOptionsPrioritizingSelections
        return VStack(alignment: .leading, spacing: 24) {
            Text(question.title)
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
        let index = draft.step - profileQuestionCount
        let dimension = MentorDimension.allCases[index]
        return MentorChoiceView(
            dimension: dimension,
            configuration: $draft.mentor,
            showsStepTitle: false,
            prioritizesSelectedOptions: true
        )
        .id(draft.step)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if let saveError {
                Text(saveError).font(.caption).foregroundStyle(.secondary)
            }
            Button {
                if isLastQuestion { complete() } else { draft.step += 1 }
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
        let profile = draft.makeProfile()
        let mentorPreferences = draft.makeMentorPreferences()
        modelContext.insert(profile)
        modelContext.insert(mentorPreferences)
        do {
            try modelContext.save()
            savedDraft = ""
            onComplete()
        } catch {
            modelContext.delete(profile)
            modelContext.delete(mentorPreferences)
            saveError = String(localized: "Your starting point couldn't be saved. Please try again.")
        }
    }
}

#Preview {
    OnboardingView(onComplete: {})
        .modelContainer(PreviewData.makeModelContainer())
}
