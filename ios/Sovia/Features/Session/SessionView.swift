import SwiftData
import SwiftUI

struct SessionView: View {
    enum Phase: Equatable {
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

    @State var response = ""
    @State var options: [String] = []
    @State var selectedAnswer: String?
    @State var note = ""
    @State var phase: Phase = .idle
    @State private var lastPrompt = ""
    @State private var conversationTurns: [ChatTurn] = []
    @State private var hasStarted = false
    @State private var summaryForConfirmation: SessionSummary?
    @State private var savedMemoryID: UUID?
    @State private var dailySnapshot: DailyReflectionSnapshot?
    @State private var recentMemories: [SessionMemoryContext]?
    @State var shouldRetrySummary = false
    @State private var showsExitConfirmation = false
    @State private var shouldSaveAfterResponse = false
    @State private var pendingMessage: String?
    @State private var shouldDismissAfterConfirmation = false
    @FocusState var isNoteFocused: Bool
    @ScaledMetric(relativeTo: .body) var responseFontSize = 19

    private let client = SessionClient()
    let inputID = "session.customAnswer"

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

    @MainActor
    private func actionContext() throws -> [SessionActionContext] {
        if let dailySnapshot { return dailySnapshot.actions }
        guard !performsDailyReflection, soviaTask == nil else { return [] }
        return try SessionActionContext.recentlyCreated(in: modelContext)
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
    func send(_ message: String) async {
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
            let contextActions = try actionContext()
            let memories = dailySnapshot?.memories ?? recentMemories ?? []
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
    func retry() async {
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
    func endSession() async {
        guard phase != .ending && phase != .saved else { return }
        shouldRetrySummary = true
        phase = .ending
        do {
            let profile = profiles.first.map { SessionProfileContext(profile: $0) }
            let mentor = SessionMentorContext(
                configuration: mentorPreferences.first?.configuration ?? .defaultConfiguration
            )
            let contextActions = try actionContext()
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
                    modelContext.insert(
                        SoviaTask(
                            title: next.title,
                            userDescription: next.description,
                            prompt: next.prompt,
                            cadence: .oneTime,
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

struct BreathingDot: View {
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

#if DEBUG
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
