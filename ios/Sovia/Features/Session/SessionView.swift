import SwiftData
import SwiftUI

struct SessionView: View {
    private enum Phase: Equatable {
        case idle
        case loading
        case ready
        case ending
        case failed(String)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [ReflectionProfile]

    let lens: ReflectionLens
    var startingPrompt: String?
    var isOnboarding = false
    var onComplete: (() -> Void)?

    @State private var threadID = UUID()
    @State private var response = ""
    @State private var options: [String] = []
    @State private var selectedAnswer: String?
    @State private var note = ""
    @State private var step = 1
    @State private var phase: Phase = .idle
    @State private var lastPrompt = ""
    @State private var conversationTurns: [ReflectionTurn] = []
    @State private var hasStarted = false
    @State private var summaryForConfirmation: SessionSummary?
    @FocusState private var isNoteFocused: Bool

    private let client = SessionClient()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                progress
                conversation
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 132)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { controls }
        .navigationTitle(isOnboarding ? String(localized: "Getting to know yourself") : lens.localizedTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isOnboarding || phase == .ending)
        .task {
            guard !hasStarted else { return }
            hasStarted = true
            await send(
                startingPrompt
                    ?? String(localized: "I'd like to explore my situation through \(lens.localizedTitle).")
            )
        }
        .sheet(item: $summaryForConfirmation) { summary in
            ActionConfirmationView(summary: summary) {
                if isOnboarding {
                    onComplete?()
                } else {
                    dismiss()
                }
            }
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(isOnboarding
                     ? String(localized: "Who you are, what you want, and where you are now")
                     : lens.localizedSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(step <= 6 ? "\(step) / 6" : "\(step)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            ProgressView(value: min(Double(step), 6), total: 6)
                .tint(.primary)
        }
    }

    @ViewBuilder
    private var conversation: some View {
        switch phase {
        case .idle, .loading, .ready:
            coachResponse
        case .ending:
            VStack(spacing: 14) {
                ProgressView()
                Text("Turning this reflection into something you can keep…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 60)
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't reach your coach", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Try again") { Task { await retry() } }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var coachResponse: some View {
        VStack(alignment: .leading, spacing: 24) {
            if !lastPrompt.isEmpty && !(isOnboarding && lastPrompt == startingPrompt) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("You")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                    Text(lastPrompt)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if response.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Thinking with you…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 24)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("A question to sit with")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                    Text(formattedResponse)
                        .font(.body)
                        .lineSpacing(7)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }

            if phase == .ready {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What feels closest?")
                        .font(.subheadline.weight(.semibold))

                    ForEach(options, id: \.self) { option in
                        answerButton(option)
                    }
                }

                HStack(alignment: .bottom, spacing: 10) {
                    Image(systemName: "pencil")
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 2)
                    TextField("Share my own thoughts…", text: $note, axis: .vertical)
                        .lineLimit(2...6)
                        .focused($isNoteFocused)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 15)
                .background(.background, in: RoundedRectangle(cornerRadius: 18))
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                }
            }
        }
    }

    private func answerButton(_ answer: String) -> some View {
        Button {
            selectedAnswer = answer
            note = ""
            isNoteFocused = false
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(answer)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selectedAnswer == answer ? "checkmark.circle.fill" : "circle")
                    .imageScale(.medium)
                    .padding(.top, 2)
            }
            .font(.body)
            .foregroundStyle(selectedAnswer == answer ? Color.white : Color.primary)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(selectedAnswer == answer ? Color.black : Color.clear, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(
                        selectedAnswer == answer ? Color.black : Color.primary.opacity(0.14),
                        lineWidth: 1
                    )
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var controls: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    Task { await endSession() }
                } label: {
                    Text("End")
                        .frame(minWidth: 72)
                }
                .buttonStyle(.glass)
                .disabled(phase != .ready)

                Spacer(minLength: 20)

                Button {
                    Task { await send(currentAnswer) }
                } label: {
                    Label("Next", systemImage: "arrow.right")
                        .labelStyle(.titleAndIcon)
                        .frame(minWidth: 96)
                }
                .buttonStyle(.glassProminent)
                .tint(.black)
                .disabled(phase != .ready || currentAnswer.isEmpty)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
    }

    private var formattedResponse: AttributedString {
        (
            try? AttributedString(
                markdown: response,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )
        ) ?? AttributedString(response)
    }

    private var currentAnswer: String {
        let customAnswer = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return customAnswer.isEmpty ? selectedAnswer ?? "" : customAnswer
    }

    @MainActor
    private func send(_ message: String) async {
        guard !message.isEmpty else { return }
        lastPrompt = message
        response = ""
        options = []
        selectedAnswer = nil
        note = ""
        phase = .loading

        do {
            let profile = profiles.first.map(SessionProfileContext.init(profile:))
            for try await event in client.streamMessage(
                threadID: threadID,
                message: message,
                profile: profile,
                onboarding: isOnboarding
            ) {
                switch event.type {
                case "delta":
                    response += event.delta ?? ""
                case "options":
                    options = event.options ?? []
                case "done":
                    step = event.step ?? step
                    phase = .ready
                default:
                    break
                }
            }
            if phase == .loading {
                phase = .ready
            }
            if !response.isEmpty {
                conversationTurns.append(
                    ReflectionTurn(userMessage: message, coachResponse: response)
                )
            }
        } catch is CancellationError {
            return
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    @MainActor
    private func retry() async {
        await send(lastPrompt)
    }

    @MainActor
    private func endSession() async {
        phase = .ending
        do {
            let summary = try await client.endSession(threadID: threadID)
            modelContext.insert(
                MemoryEntry(
                    date: .now,
                    category: summary.memory.category,
                    title: summary.memory.title,
                    detail: summary.memory.summary,
                    artwork: step % 4,
                    conversation: conversationTurns
                )
            )
            if summary.profilePatch?.hasChanges == true {
                let profile = profiles.first ?? ReflectionProfile()
                if profiles.first == nil {
                    modelContext.insert(profile)
                }
                if let patch = summary.profilePatch {
                    profile.apply(patch)
                }
            }
            try modelContext.save()
            summaryForConfirmation = summary
            phase = .ready
        } catch is CancellationError {
            phase = .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

private struct ActionConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let summary: SessionSummary
    let onComplete: () -> Void
    @State private var selectedActions: Set<SuggestedAction>

    init(summary: SessionSummary, onComplete: @escaping () -> Void) {
        self.summary = summary
        self.onComplete = onComplete
        _selectedActions = State(initialValue: Set(summary.actions))
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Reflection saved") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(summary.title)
                            .font(.headline)
                        Text(summary.summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                if summary.profilePatch?.hasChanges == true {
                    Section("Profile updated") {
                        Text("This reflection added or updated details in Me.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if !summary.actions.isEmpty {
                    Section("Choose actions to add") {
                        ForEach(summary.actions) { action in
                            Button {
                                if selectedActions.contains(action) {
                                    selectedActions.remove(action)
                                } else {
                                    selectedActions.insert(action)
                                }
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: selectedActions.contains(action) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(.primary)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(action.title)
                                            .foregroundStyle(.primary)
                                        Text("In \(action.dueInDays) days")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Session complete")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { finishWithoutActions() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        addSelectedActions()
                    } label: {
                        if selectedActions.isEmpty {
                            Text("Done")
                        } else {
                            Text("Add \(selectedActions.count)")
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func finishWithoutActions() {
        dismiss()
        onComplete()
    }

    private func addSelectedActions() {
        for action in selectedActions {
            let dueDate = Calendar.current.date(byAdding: .day, value: action.dueInDays, to: .now) ?? .now
            modelContext.insert(
                ActionItem(
                    title: action.title,
                    dueDate: dueDate
                )
            )
        }
        try? modelContext.save()
        dismiss()
        onComplete()
    }
}

#Preview {
    NavigationStack {
        SessionView(lens: .samples[0], startingPrompt: "I'm facing a decision")
    }
    .modelContainer(for: [ActionItem.self, MemoryEntry.self], inMemory: true)
}
