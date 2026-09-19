import SwiftData
import SwiftUI

struct OnboardingQuestion {
    let title: String
    let hint: String
    let options: [String]

    static let all: [Self] = [
        .init(
            title: String(localized: "Where are you in life right now?"),
            hint: String(localized: "Choose what feels closest. You can add a little context in your own words."),
            options: [String(localized: "Studying"), String(localized: "Working"), String(localized: "In transition"), String(localized: "Taking a break"), String(localized: "Figuring things out")]
        ),
        .init(
            title: String(localized: "What's been on your mind the most lately?"),
            hint: String(localized: "It could be a decision, a relationship, work, your future — or something harder to name."),
            options: [String(localized: "A decision"), String(localized: "A relationship"), String(localized: "Work or studying"), String(localized: "My future"), String(localized: "Something harder to name")]
        ),
        .init(
            title: String(localized: "What is important to you?"),
            hint: String(localized: "Choose something important to you. Add what it means to you."),
            options: [String(localized: "Autonomy"), String(localized: "Close relationships"), String(localized: "Learning and growth"), String(localized: "Stability"), String(localized: "Meaningful work")]
        ),
        .init(
            title: String(localized: "Is there a long-term goal you have decided to pursue?"),
            hint: String(localized: "Only include something you've decided to pursue. It's okay not to have a goal yet."),
            options: [String(localized: "Develop my career"), String(localized: "Build something of my own"), String(localized: "Continue my education"), String(localized: "Invest in my relationships"), String(localized: "I'm not sure yet")]
        ),
        .init(
            title: String(localized: "If the next few months went well, what would be different?"),
            hint: String(localized: "Think less about what you “should” do — and more about what you'd actually like to change."),
            options: [String(localized: "More clarity"), String(localized: "More room for myself"), String(localized: "Closer relationships"), String(localized: "Progress on something meaningful"), String(localized: "Feeling less stuck")]
        ),
        .init(
            title: String(localized: "What would you like Sovia to help you with right now?"),
            hint: String(localized: "This is a starting point. You can change it whenever you need."),
            options: [String(localized: "Understand myself"), String(localized: "Find direction"), String(localized: "Make a decision"), String(localized: "Make a change"), String(localized: "Just think"), String(localized: "Other")]
        )
    ]
}

struct OnboardingDraft: Codable, Equatable {
    var step = 0
    var selections = Array(repeating: "", count: 6)
    var notes = Array(repeating: "", count: 6)
    var customHelp = false
    var mentor = MentorConfiguration.defaultConfiguration

    private enum CodingKeys: String, CodingKey {
        case step, selections, notes, customHelp, mentor
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        step = try container.decodeIfPresent(Int.self, forKey: .step) ?? 0
        selections = try container.decodeIfPresent([String].self, forKey: .selections) ?? Array(repeating: "", count: 6)
        notes = try container.decodeIfPresent([String].self, forKey: .notes) ?? Array(repeating: "", count: 6)
        customHelp = try container.decodeIfPresent(Bool.self, forKey: .customHelp) ?? false
        mentor = try container.decodeIfPresent(MentorConfiguration.self, forKey: .mentor) ?? .defaultConfiguration
    }

    func answer(at index: Int) -> String {
        let isOther = index == 5 && customHelp
        let selection = isOther ? "" : selections[index]
        return [selection, notes[index].trimmingCharacters(in: .whitespacesAndNewlines)]
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }

    @MainActor
    func makeProfile(at date: Date = .now) -> ReflectionProfile {
        let profile = ReflectionProfile()
        let answers = (0..<6).map { answer(at: $0) }
        profile.lifeContext = answers[0]
        profile.currentFocus = answers[1].isEmpty ? [] : [answers[1]]
        profile.values = answers[2].isEmpty ? [] : [answers[2]]
        let uncertain = selections[3] == String(localized: "I'm not sure yet")
        // A note under "not sure" is not an explicit commitment.
        profile.goals = uncertain || answers[3].isEmpty ? [] : [answers[3]]
        profile.desiredChanges = answers[4].isEmpty ? [] : [answers[4]]
        profile.onboardingAnswers = answers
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
    @FocusState private var isInputFocused: Bool
    let onComplete: () -> Void

    private let profileQuestionCount = OnboardingQuestion.all.count
    private var totalSteps: Int { profileQuestionCount + MentorDimension.allCases.count }
    private var isReview: Bool { draft.step == totalSteps }
    private var isProfileQuestion: Bool { draft.step < profileQuestionCount }
    private var canContinue: Bool {
        isReview || !isProfileQuestion || !draft.answer(at: draft.step).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ProgressView(value: Double(min(draft.step + 1, totalSteps)), total: Double(totalSteps))
                        .accessibilityLabel("Onboarding progress")
                    if isReview {
                        review
                    } else if isProfileQuestion {
                        question
                    } else {
                        mentorQuestion
                    }
                }
                .padding(28)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle(isProfileQuestion || isReview ? String(localized: "Getting to know you") : String(localized: "Create your mentor"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if draft.step > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            isInputFocused = false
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
                   let restored = try? JSONDecoder().decode(OnboardingDraft.self, from: data),
                   (0...totalSteps).contains(restored.step), restored.selections.count == 6, restored.notes.count == 6 {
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
        return VStack(alignment: .leading, spacing: 24) {
            Text("\(draft.step + 1) / \(totalSteps)")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(question.title)
                .font(.system(.title, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(question.hint)
                .font(.body).foregroundStyle(.secondary)
            VStack(spacing: 10) {
                ForEach(question.options, id: \.self) { option in
                    let isSelected = draft.selections[draft.step] == option
                    Button {
                        draft.selections[draft.step] = isSelected ? "" : option
                        if draft.step == 5 { draft.customHelp = !isSelected && option == question.options.last }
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
            TextField("Or use your own words…", text: $draft.notes[draft.step], axis: .vertical)
                .lineLimit(3...6)
                .padding(16)
                .background(.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 16))
                .focused($isInputFocused)
                .accessibilityIdentifier("onboarding.notes")
        }
        .id(draft.step)
    }

    private var mentorQuestion: some View {
        let index = draft.step - profileQuestionCount
        let dimension = MentorDimension.allCases[index]
        return VStack(alignment: .leading, spacing: 24) {
            Text("\(draft.step + 1) / \(totalSteps)")
                .font(.subheadline).foregroundStyle(.secondary)
            MentorChoiceView(
                dimension: dimension,
                configuration: $draft.mentor,
                showsStepTitle: false
            )
        }
        .id(draft.step)
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Your starting point")
                .font(.system(.title, design: .serif).weight(.semibold))
            Text("These are your words, a starting point for understanding you. You can edit your profile as things change.")
                .foregroundStyle(.secondary)
            ForEach(0..<6, id: \.self) { index in
                Button {
                    draft.step = index
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(OnboardingQuestion.all[index].title).font(.subheadline.weight(.semibold))
                        let answer = draft.answer(at: index)
                        Text(answer.isEmpty ? String(localized: "Not answered yet") : answer)
                            .font(.body).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
            }
            Divider()
            VStack(alignment: .leading, spacing: 14) {
                Text("Meet your mentor")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                Text("These are starting points, not rigid rules. Sovia will use them to shape how it talks with you, helps you, and approaches your questions.")
                    .foregroundStyle(.secondary)
                ForEach(MentorDimension.allCases) { dimension in
                    Button {
                        draft.step = profileQuestionCount + (MentorDimension.allCases.firstIndex(of: dimension) ?? 0)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(dimension.title).font(.subheadline.weight(.semibold))
                            Text(mentorSummary(for: dimension))
                                .font(.body).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func mentorSummary(for dimension: MentorDimension) -> String {
        let selected = dimension.selections(in: draft.mentor)
        let names = selected.compactMap { id in dimension.options.first { $0.id == id }?.title }
        return names.isEmpty ? String(localized: "No preference") : names.joined(separator: " · ")
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if let saveError {
                Text(saveError).font(.caption).foregroundStyle(.secondary)
            }
            Button {
                isInputFocused = false
                if isReview { complete() } else { draft.step += 1 }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.right")
                    Text(isReview ? String(localized: "Save my starting point") : String(localized: "Continue"))
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(!canContinue)
            .accessibilityIdentifier("onboarding.continue")
            if !isReview && isProfileQuestion {
                Button("Skip for now") {
                    isInputFocused = false
                    draft.selections[draft.step] = ""
                    draft.notes[draft.step] = ""
                    if draft.step == 5 { draft.customHelp = false }
                    draft.step += 1
                }
                .font(.subheadline)
                .frame(minHeight: 44)
            }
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
