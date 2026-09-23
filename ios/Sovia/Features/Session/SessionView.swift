import SwiftData
import SwiftUI

struct SessionView: View {
    private enum Phase: Equatable {
        case idle
        case loading
        case ready
        case ending
        case saved
        case failed
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionAccess.self) private var subscriptionAccess
    @Query private var profiles: [ReflectionProfile]
    @Query private var mentorPreferences: [MentorPreferences]

    let startingPrompt: String
    var isDailyReflection = false
    var soviaTask: SoviaTask?

    @State private var response = ""
    @State private var options: [String] = []
    @State private var selectedAnswer: String?
    @State private var note = ""
    @State private var phase: Phase = .idle
    @State private var lastPrompt = ""
    @State private var conversationTurns: [ChatTurn] = []
    @State private var hasStarted = false
    @State private var summaryForConfirmation: SessionSummary?
    @State private var savedMemoryID: UUID?
    @State private var dailySnapshot: DailyReflectionSnapshot?
    @State private var recentMemories: [SessionMemoryContext]?
    @State private var shouldRetrySummary = false
    @State private var showsExitConfirmation = false
    @State private var shouldSaveAfterResponse = false
    @State private var pendingMessage: String?
    @State private var shouldDismissAfterConfirmation = false
    @FocusState private var isNoteFocused: Bool
    @ScaledMetric(relativeTo: .body) private var responseFontSize = 19

    private let client = SessionClient()
    private let inputID = "session.customAnswer"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    conversation(proxy: proxy)
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                if case .failed = phase {
                    retryControl
                } else {
                    controls
                }
            }
            .onGeometryChange(for: CGFloat.self) { geometry in
                geometry.size.height
            } action: { _ in
                revealInput(using: proxy)
            }
            .onChange(of: isNoteFocused) { _, focused in
                if focused {
                    selectedAnswer = nil
                    revealInput(using: proxy)
                }
            }
        }
        .navigationTitle(soviaTask?.displayTitle ?? (performsDailyReflection ? String(localized: "Daily Reflection") : String(localized: "Conversation")))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if phase != .ending {
                    Button {
                        isNoteFocused = false
                        showsExitConfirmation = true
                    } label: {
                        Image(systemName: "chevron.backward")
                    }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("session.back")
                }
            }
        }
        .toolbarVisibility(.hidden, for: .tabBar)
        .task {
            guard !hasStarted else { return }
            hasStarted = true
            await send(startingPrompt)
        }
        .sheet(item: $summaryForConfirmation, onDismiss: finishAfterConfirmation) { summary in
            ActionConfirmationView(summary: summary, memoryID: savedMemoryID) {
                if soviaTask?.isStartHere == true {
                    try subscriptionAccess.markStarterCompleted()
                }
                shouldDismissAfterConfirmation = true
            }
        }
        .alert("Save this conversation?", isPresented: $showsExitConfirmation) {
            Button("Save") {
                saveBeforeExiting()
            }
            Button("Don't Save", role: .destructive) {
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Sovia will summarize this conversation and save it to your memories.")
        }
        .onChange(of: subscriptionAccess.hasPremium) { _, hasPremium in
            guard hasPremium, let pendingMessage else { return }
            self.pendingMessage = nil
            Task { await send(pendingMessage) }
        }
        .onChange(of: subscriptionAccess.isPaywallPresented) { _, isPresented in
            if !isPresented, !subscriptionAccess.hasPremium {
                pendingMessage = nil
            }
        }
    }

    private var performsDailyReflection: Bool {
        isDailyReflection || soviaTask?.cadence == .daily
    }

    @ViewBuilder
    private func conversation(proxy: ScrollViewProxy) -> some View {
        switch phase {
        case .idle, .loading, .ready, .saved:
            coachResponse(proxy: proxy)
        case .ending:
            VStack(spacing: 14) {
                ProgressView()
                Text("Saving this conversation…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 60)
        case .failed:
            failureContent
        }
    }

    private var failureContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            speakerMark("Sovia", isUser: false)

            VStack(alignment: .leading, spacing: 12) {
                Text(shouldRetrySummary ? String(localized: "This conversation hasn't been saved yet") : String(localized: "Let's pause for a moment"))
                    .font(.system(.title2, design: .serif))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(shouldRetrySummary ? String(localized: "We couldn't finish saving. You can try again here.") : String(localized: "Sovia couldn't respond just now. Try again when you're ready."))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }

        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 32)
        .accessibilityIdentifier("session.failure")
    }

    private var retryControl: some View {
        Button {
            Task { await retry() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.clockwise")
                Text("Try again")
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .foregroundStyle(.primary)
        .accessibilityIdentifier("session.retry")
        .padding(.horizontal, 28)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }

    private func coachResponse(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 44) {
            VStack(alignment: .leading, spacing: 20) {
                speakerMark("Sovia", isUser: false)

                if response.isEmpty {
                    HStack(spacing: 10) {
                        BreathingDot()
                        Text("Thinking with you")
                            .font(.system(size: responseFontSize, weight: .regular))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(formattedResponse)
                        .font(.system(size: responseFontSize, weight: .regular))
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .foregroundStyle(.primary)
                }
            }

            if phase == .ready {
                VStack(alignment: .trailing, spacing: 20) {
                    speakerMark(String(localized: "session.speaker.me", defaultValue: "Me", comment: "Speaker label above the user's messages"), isUser: true)

                    VStack(spacing: 12) {
                        ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                            answerButton(option)
                        }
                        customAnswerInput(proxy: proxy)
                    }
                    .padding(.horizontal, -8)
                }
            }
        }
    }

    private func speakerMark(_ name: String, isUser: Bool) -> some View {
        Text(verbatim: name)
            .font(.body.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private func answerButton(_ answer: String) -> some View {
        Button {
            selectedAnswer = answer
            isNoteFocused = false
        } label: {
            Text(answer)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.subheadline)
                .lineSpacing(4)
            .foregroundStyle(.primary)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(selectedAnswer == answer ? Color.primary : Color.primary.opacity(0.12), lineWidth: selectedAnswer == answer ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selectedAnswer == answer ? .isSelected : [])
    }

    private func customAnswerInput(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Say it in my own words…", text: $note, axis: .vertical)
                .font(.subheadline)
                .lineLimit(1...6)
                .lineSpacing(4)
                .focused($isNoteFocused)
                .onChange(of: note) { _, _ in
                    if isNoteFocused { selectedAnswer = nil }
                }
                .accessibilityIdentifier("session.input")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(isCustomAnswerSelected ? Color.primary : Color.primary.opacity(0.12), lineWidth: isCustomAnswerSelected ? 2 : 1)
        }
        .id(inputID)
        .onGeometryChange(for: CGFloat.self) { geometry in
            geometry.size.height
        } action: { _ in
            revealInput(using: proxy)
        }
        .accessibilityAddTraits(isCustomAnswerSelected ? .isSelected : [])
    }

    private var isCustomAnswerSelected: Bool {
        selectedAnswer == nil && (isNoteFocused || !note.isEmpty)
    }

    private func revealInput(using proxy: ScrollViewProxy) {
        guard isNoteFocused else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo(inputID, anchor: .bottom)
        }
    }

    private var controls: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    isNoteFocused = false
                    Task { await endSession() }
                } label: {
                    Label("Finish", systemImage: "stop")
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 104, minHeight: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .disabled(phase != .ready)

                Spacer(minLength: 20)

                Button {
                    isNoteFocused = false
                    Task { await send(currentAnswer) }
                } label: {
                    Label("Send", systemImage: "paperplane")
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 104, minHeight: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .disabled(phase != .ready || currentAnswer.isEmpty)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(.background)
    }

    private var formattedResponse: AttributedString {
        (
            try? AttributedString(
                markdown: response.trimmingCharacters(in: .whitespacesAndNewlines),
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )
        ) ?? AttributedString(response.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var currentAnswer: String {
        selectedAnswer ?? note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    #if DEBUG
    fileprivate static func failurePreview(saving: Bool = false) -> SessionView {
        var view = SessionView(startingPrompt: "", isDailyReflection: true)
        view._hasStarted = State(initialValue: true)
        view._shouldRetrySummary = State(initialValue: saving)
        view._phase = State(initialValue: .failed)
        return view
    }

    fileprivate static func preview(loading: Bool) -> SessionView {
        var view = SessionView(startingPrompt: "I keep thinking about quitting my job to pursue illustration, but I'm scared I'm being unrealistic.")
        view._hasStarted = State(initialValue: true)
        view._lastPrompt = State(initialValue: "I keep thinking about quitting my job to pursue illustration, but I'm scared I'm being unrealistic.")
        view._response = State(initialValue: loading ? "" : PreviewData.conversationResponse)
        view._options = State(initialValue: PreviewData.conversationOptions)
        view._selectedAnswer = State(initialValue: loading ? nil : PreviewData.conversationOptions[0])
        view._phase = State(initialValue: loading ? .loading : .ready)
        return view
    }
    #endif

    @MainActor
    private func send(_ message: String) async {
        guard !message.isEmpty else { return }
        guard await authorize(message) else { return }
        shouldRetrySummary = false
        lastPrompt = message
        response = ""
        options = []
        selectedAnswer = nil
        note = ""
        phase = .loading

        do {
            if performsDailyReflection && dailySnapshot == nil {
                if try MemoryEntry.dailyReflection(on: .now, in: modelContext) != nil {
                    dismiss()
                    return
                }
                dailySnapshot = try DailyReflectionSnapshot.load(in: modelContext)
            } else if !performsDailyReflection && recentMemories == nil {
                recentMemories = try SessionMemoryContext.latest(in: modelContext)
            }
            let profile = profiles.first.map { SessionProfileContext(profile: $0) }
            let mentor = SessionMentorContext(
                configuration: mentorPreferences.first?.configuration ?? .defaultConfiguration
            )
            let contextActions: [SessionActionContext]
            let memories: [SessionMemoryContext]
            if let dailySnapshot {
                contextActions = dailySnapshot.actions
                memories = dailySnapshot.memories
            } else {
                contextActions = []
                memories = recentMemories ?? []
            }
            for try await event in client.streamMessage(
                messages: SessionConversationMessage.conversation(conversationTurns, appending: message),
                profile: profile,
                mentor: mentor,
                actions: contextActions,
                memories: memories,
                dailyReflection: dailySnapshot?.context,
                taskContext: soviaTask.map(SessionTaskContext.init)
            ) {
                switch event.type {
                case "delta":
                    response += event.delta ?? ""
                case "options":
                    options = event.options ?? []
                default:
                    break
                }
            }
            if phase == .loading {
                phase = .ready
            }
            if !response.isEmpty {
                conversationTurns.append(
                    ChatTurn(userMessage: message, coachResponse: response)
                )
            }
            if shouldSaveAfterResponse {
                shouldSaveAfterResponse = false
                await endSession()
            }
        } catch is CancellationError {
            return
        } catch {
            phase = .failed
        }
    }

    @MainActor
    private func authorize(_ message: String) async -> Bool {
        let isStartHere = soviaTask?.isStartHere == true
        switch await subscriptionAccess.resolvedDecision(isStartHere: isStartHere) {
        case .allow:
            pendingMessage = nil
            return true
        case .showPaywall:
            pendingMessage = message
            subscriptionAccess.presentPaywall()
            return false
        case .waitForSubscription:
            pendingMessage = nil
            return false
        }
    }

    private func finishAfterConfirmation() {
        guard shouldDismissAfterConfirmation else { return }
        shouldDismissAfterConfirmation = false
        let shouldPresentPaywall = soviaTask?.isStartHere == true && !subscriptionAccess.hasPremium
        dismiss()
        guard shouldPresentPaywall else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled, !subscriptionAccess.hasPremium else { return }
            subscriptionAccess.presentPaywall()
        }
    }

    @MainActor
    private func retry() async {
        if shouldRetrySummary {
            await endSession()
        } else {
            await send(lastPrompt)
        }
    }

    private func saveBeforeExiting() {
        if phase == .idle || phase == .loading {
            shouldSaveAfterResponse = true
        } else {
            Task { await endSession() }
        }
    }

    @MainActor
    private func endSession() async {
        guard phase != .ending && phase != .saved else { return }
        shouldRetrySummary = true
        phase = .ending
        do {
            let profile = profiles.first.map { SessionProfileContext(profile: $0) }
            let mentor = SessionMentorContext(
                configuration: mentorPreferences.first?.configuration ?? .defaultConfiguration
            )
            let contextActions = dailySnapshot?.actions ?? []
            let memories = dailySnapshot?.memories ?? recentMemories ?? []
            let summary = try await client.endSession(
                messages: SessionConversationMessage.conversation(conversationTurns),
                profile: profile,
                mentor: mentor,
                actions: contextActions,
                memories: memories,
                dailyReflection: dailySnapshot?.context,
                taskContext: soviaTask.map(SessionTaskContext.init)
            )
            let completedAt = Date.now
            if performsDailyReflection, try MemoryEntry.dailyReflection(on: completedAt, in: modelContext) != nil {
                dismiss()
                return
            }
            let memoryConversation = soviaTask != nil || performsDailyReflection
                ? conversationTurns.removingInitialUserPrompt()
                : conversationTurns
            let memory = MemoryEntry(
                date: completedAt,
                title: summary.memory.title,
                summary: summary.memory.summary,
                conversation: memoryConversation,
                category: .generatedBy(
                    taskCadence: soviaTask?.cadence,
                    isDailyReflection: performsDailyReflection
                ),
                soviaTaskID: soviaTask?.id
            )
            modelContext.insert(memory)
            if let soviaTask {
                soviaTask.markCompleted(at: completedAt)
                if soviaTask.cadence == .oneTime, let next = summary.nextTask {
                    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: completedAt) ?? completedAt
                    modelContext.insert(
                        SoviaTask(
                            title: next.title,
                            userDescription: next.description,
                            prompt: next.prompt,
                            cadence: .oneTime,
                            startDate: tomorrow,
                            createdAt: completedAt
                        )
                    )
                }
            }
            do {
                try modelContext.save()
            } catch {
                modelContext.rollback()
                throw error
            }
            savedMemoryID = memory.id
            summaryForConfirmation = summary
            shouldRetrySummary = false
            phase = .saved
        } catch is CancellationError {
            phase = .ready
        } catch {
            phase = .failed
        }
    }
}

private struct BreathingDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(.primary)
            .frame(width: 14, height: 14)
            .phaseAnimator(reduceMotion ? [true] : [false, true]) { dot, expanded in
                dot
                    .scaleEffect(expanded ? 1 : 0.72)
                    .opacity(expanded ? 0.85 : 0.4)
            } animation: { _ in
                .easeInOut(duration: 1.2)
            }
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}

private struct ActionConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var profiles: [ReflectionProfile]
    @State private var approveProfileUpdates = true
    @State private var saveError: String?
    @State private var didSaveChoices = false

    let summary: SessionSummary
    let memoryID: UUID?
    let onComplete: () throws -> Void
    @State private var selectedActions: Set<SuggestedAction>
    @ScaledMetric(relativeTo: .body) private var summaryFontSize = 19

    init(summary: SessionSummary, memoryID: UUID?, onComplete: @escaping () throws -> Void) {
        self.summary = summary
        self.memoryID = memoryID
        self.onComplete = onComplete
        _selectedActions = State(initialValue: Set(summary.actions))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(summary.memory.title)
                            .font(.system(.title, design: .serif).weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(summary.memory.summary)
                            .font(.system(size: summaryFontSize, weight: .regular))
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if summary.profilePatch.hasChanges {
                        let patch = summary.profilePatch
                        Divider()
                        VStack(alignment: .leading, spacing: 24) {
                            Text("Update personal profile")
                                .font(.title3.weight(.semibold))
                                .accessibilityAddTraits(.isHeader)
                            VStack(alignment: .leading, spacing: 24) {
                                ForEach(Array(patch.suggestions.enumerated()), id: \.offset) { _, suggestion in
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(suggestion.title)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Text(suggestion.details)
                                            .font(.body)
                                            .lineSpacing(4)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            Toggle("Save to my profile", isOn: $approveProfileUpdates)
                                .font(.body)
                                .tint(Color.primary.opacity(0.65))
                                .padding(.top, 8)
                                .accessibilityIdentifier("session.approveProfileUpdates")
                        }
                    }

                    if !summary.actions.isEmpty {
                        Divider()
                        VStack(alignment: .leading, spacing: 20) {
                            Text("Choose actions to add")
                                .font(.title3.weight(.semibold))
                                .accessibilityAddTraits(.isHeader)
                            VStack(spacing: 0) {
                                ForEach(Array(summary.actions.enumerated()), id: \.element.id) { index, action in
                                    if index > 0 { Divider() }
                                    actionChoice(action)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { confirmationButton }
            .navigationTitle("Session complete")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        finishWithoutActions()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Not now")
                }
            }
        }
        .presentationDetents([.large])
    }

    private func actionChoice(_ action: SuggestedAction) -> some View {
        let isSelected = selectedActions.contains(action)
        return Button {
            if isSelected {
                selectedActions.remove(action)
            } else {
                selectedActions.insert(action)
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(action.title)
                        .font(.body)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("In \(action.dueInDays) days")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.light))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary.opacity(0.5))
            }
            .foregroundStyle(.primary)
            .padding(.vertical, 18)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var confirmationButton: some View {
        Button {
            addSelectedActions()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.right")
                if selectedActions.isEmpty {
                    Text("Done")
                } else {
                    Text("Add \(selectedActions.count)")
                }
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background(.background)
        .alert("Couldn't save your choices", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK") { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
    }

    private func finishWithoutActions() {
        completeConfirmation()
    }

    private func addSelectedActions() {
        if !didSaveChoices {
            for action in selectedActions {
                let targetDay = Calendar.current.date(byAdding: .day, value: action.dueInDays, to: .now) ?? .now
                let dueDate = ActionItem.endOfDay(containing: targetDay)
                modelContext.insert(
                    ActionItem(
                        title: action.title,
                        dueDate: dueDate,
                        memoryID: memoryID
                    )
                )
            }
            if approveProfileUpdates, summary.profilePatch.hasChanges {
                let patch = summary.profilePatch
                let profile = profiles.first ?? ReflectionProfile()
                if profile.modelContext == nil { modelContext.insert(profile) }
                profile.apply(patch)
            }
            do {
                try modelContext.save()
                didSaveChoices = true
            } catch {
                modelContext.rollback()
                saveError = error.localizedDescription
                return
            }
        }

        completeConfirmation()
    }

    private func completeConfirmation() {
        do {
            try onComplete()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("App Store 3 · Clear your mind. Find your next step.") {
    ActionConfirmationView(summary: PreviewData.makeSessionSummary(), memoryID: UUID(), onComplete: {})
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("App Store 2 · No rushed answers. See things more clearly.") {
    NavigationStack {
        SessionView.preview(loading: false)
    }
    .environment(SubscriptionAccess.preview)
    .modelContainer(for: [ActionItem.self, MemoryEntry.self, ReflectionProfile.self], inMemory: true)
}

#Preview("Daily Reflection unavailable · Chinese") {
    NavigationStack { SessionView.failurePreview() }
        .environment(SubscriptionAccess.preview)
        .environment(\.locale, Locale(identifier: "zh-Hans"))
        .modelContainer(for: [ActionItem.self, MemoryEntry.self, ReflectionProfile.self], inMemory: true)
}

#Preview("Conversation not saved") {
    NavigationStack { SessionView.failurePreview(saving: true) }
        .environment(SubscriptionAccess.preview)
        .modelContainer(for: [ActionItem.self, MemoryEntry.self, ReflectionProfile.self], inMemory: true)
}

#Preview("Thinking") {
    NavigationStack {
        SessionView.preview(loading: true)
    }
    .environment(SubscriptionAccess.preview)
    .modelContainer(for: [ActionItem.self, MemoryEntry.self, ReflectionProfile.self], inMemory: true)
}
#endif
