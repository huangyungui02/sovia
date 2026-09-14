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

    let lens: ReflectionLens
    var startingPrompt: String?

    @State private var threadID = UUID()
    @State private var response = ""
    @State private var options: [String] = []
    @State private var selectedAnswer: String?
    @State private var note = ""
    @State private var step = 1
    @State private var phase: Phase = .idle
    @State private var lastPrompt = ""
    @State private var hasStarted = false
    @State private var summaryForConfirmation: SessionSummary?
    @FocusState private var isNoteFocused: Bool

    private let client = SessionClient()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                artwork
                progress
                conversation
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 110)
        }
        .safeAreaInset(edge: .bottom) { controls }
        .navigationTitle(lens.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(phase == .ending)
        .task {
            guard !hasStarted else { return }
            hasStarted = true
            await send(startingPrompt ?? "I'd like to explore my situation through \(lens.title).")
        }
        .sheet(item: $summaryForConfirmation) { summary in
            ActionConfirmationView(summary: summary) {
                dismiss()
            }
        }
    }

    private var artwork: some View {
        ZStack(alignment: .bottomLeading) {
            MountainArtwork(palette: lens.artwork).frame(height: 150)
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(lens.title).font(.title3.weight(.semibold))
                Text(lens.subtitle).font(.subheadline)
            }
            .foregroundStyle(.white)
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.top, 6)
    }

    private var progress: some View {
        HStack(spacing: 12) {
            ProgressView(value: min(Double(step), 6), total: 6)
            Text(step <= 6 ? "\(step) / 6" : "\(step)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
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
        VStack(alignment: .leading, spacing: 14) {
            if !lastPrompt.isEmpty {
                Text(lastPrompt)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if response.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Thinking with you…")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 18)
            } else {
                Text(response)
                    .font(.title3.weight(.medium))
                    .lineSpacing(5)
                    .textSelection(.enabled)
            }

            if phase == .ready {
                ForEach(options, id: \.self) { option in
                    answerButton(option)
                }

                HStack(alignment: .bottom, spacing: 10) {
                    Image(systemName: "pencil")
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 2)
                    TextField("Share my own thoughts…", text: $note, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($isNoteFocused)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(.background, in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color(.separator)))
            }
        }
    }

    private func answerButton(_ answer: String) -> some View {
        Button {
            selectedAnswer = answer
            note = ""
            isNoteFocused = false
        } label: {
            HStack {
                Text(answer)
                    .multilineTextAlignment(.leading)
                Spacer()
                if selectedAnswer == answer { Image(systemName: "checkmark") }
            }
            .font(.subheadline)
            .foregroundStyle(selectedAnswer == answer ? Color.white : Color.primary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(selectedAnswer == answer ? Color.black : Color.clear, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(.separator)))
        }
        .buttonStyle(.plain)
    }

    private var controls: some View {
        HStack {
            Button("End") {
                Task { await endSession() }
            }
            .foregroundStyle(.secondary)
            .disabled(phase != .ready)

            Spacer()

            Button {
                Task { await send(currentAnswer) }
            } label: {
                Label("Next", systemImage: "arrow.right")
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .disabled(phase != .ready || currentAnswer.isEmpty)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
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
            for try await event in client.streamMessage(threadID: threadID, message: message) {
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
                    artwork: step % 4
                )
            )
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
                                        Text("\(action.category) · in \(action.dueInDays) days")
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
                    Button(selectedActions.isEmpty ? "Done" : "Add \(selectedActions.count)") {
                        addSelectedActions()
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
                    category: action.category,
                    secondaryTag: action.tag,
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
