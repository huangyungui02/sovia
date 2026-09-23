import AVFoundation
import SwiftData
import SwiftUI

private enum HomeSession: Hashable {
    case task(UUID)
    case freeform(String)
}

private enum HomePendingAction: Hashable {
    case task(UUID)
    case input(SessionInputMode)
    case freeform(String)
}

struct HomeView: View {
    @Environment(SubscriptionAccess.self) private var subscriptionAccess
    @Query(sort: \MemoryEntry.date, order: .reverse) private var memories: [MemoryEntry]
    @Query(sort: \SoviaTask.createdAt) private var tasks: [SoviaTask]
    @Query(sort: \ActionItem.createdAt) private var actions: [ActionItem]
    @State private var submittedPrompt = ""
    @State private var selectedSession: HomeSession?
    @State private var inputMode: SessionInputMode?
    @State private var selectedDate = Calendar.current.startOfDay(for: Date.now)
    @State private var showsMentorSettings = false
    @State private var pendingAction: HomePendingAction?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            ScrollView {
                HomeCalendarView(selectedDate: $selectedDate, today: timeline.date, completedDates: activityDates)
                    .padding(.horizontal, 20)

                homeFeed(at: selectedDate, today: timeline.date)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .onChange(of: Calendar.current.startOfDay(for: timeline.date)) { previous, current in
                if Calendar.current.isDate(selectedDate, inSameDayAs: previous) {
                    selectedDate = current
                }
            }
        }
        .safeAreaInset(edge: .bottom) { sessionActions }
        .navigationTitle("Sovia")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showsMentorSettings = true
                } label: {
                    Image(systemName: "camera.filters")
                }
                .accessibilityLabel("Customize Sovia")
                .accessibilityIdentifier("home.mentorSettings")
            }
        }
        .sheet(isPresented: $showsMentorSettings) {
            MentorSettingsView()
        }
        .sheet(item: $inputMode, onDismiss: {
            if !submittedPrompt.isEmpty {
                request(.freeform(submittedPrompt), isStartHere: false)
            }
        }) { mode in
            SessionInputSheet(mode: mode) { prompt in
                submittedPrompt = prompt
            }
        }
        .navigationDestination(item: $selectedSession) { destination in
            switch destination {
            case .task(let id):
                if let task = tasks.first(where: { $0.id == id }) {
                    SessionView(startingPrompt: task.sessionPrompt, soviaTask: task)
                }
            case .freeform(let prompt):
                SessionView(startingPrompt: prompt)
            }
        }
        .onChange(of: subscriptionAccess.hasPremium) { _, hasPremium in
            guard hasPremium, let pendingAction else { return }
            self.pendingAction = nil
            perform(pendingAction)
        }
        .onChange(of: subscriptionAccess.isPaywallPresented) { _, isPresented in
            if !isPresented, !subscriptionAccess.hasPremium {
                pendingAction = nil
            }
        }
    }

    private var activityDates: [Date] {
        memories.map(\.date) + actions.compactMap(\.completedAt)
    }

    private func explorationTasks(on date: Date, today: Date) -> [SoviaTask] {
        tasks
            .filter(\.hasSupportedCadence)
            .filter { $0.occurs(on: date, today: today) }
            .filter { completionMemory(for: $0, on: date) == nil }
            .sorted { lhs, rhs in
                cadenceOrder(lhs.cadence) < cadenceOrder(rhs.cadence)
            }
    }

    private func completionMemory(for task: SoviaTask, on date: Date) -> MemoryEntry? {
        memories.first { memory in
            guard Calendar.current.isDate(memory.date, inSameDayAs: date) else { return false }
            if memory.soviaTaskID == task.id { return true }
            return task.cadence == .daily && memory.soviaTaskID == nil
                && memory.category == .dailyReflection
        }
    }

    private func activeActions(on date: Date, today: Date) -> [ActionItem] {
        actions
            .filter { $0.isPending(on: date, asOf: today) }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private func completedActions(on date: Date) -> [ActionItem] {
        actions
            .filter { $0.isComplete && Calendar.current.isDate($0.completionDate, inSameDayAs: date) }
            .sorted { $0.completionDate > $1.completionDate }
    }

    private func memories(on date: Date) -> [MemoryEntry] {
        memories
            .filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.date > $1.date }
    }

    private func cadenceOrder(_ cadence: TaskCadence) -> Int {
        switch cadence {
        case .oneTime: 0
        case .daily: 1
        }
    }

    private func homeFeed(at date: Date, today: Date) -> some View {
        let calendar = Calendar.current
        let selectedDay = calendar.startOfDay(for: date)
        let todayStart = calendar.startOfDay(for: today)
        let isPast = selectedDay < todayStart
        let exploration = isPast ? [] : explorationTasks(on: selectedDay, today: today)
        let inProgress = isPast ? [] : activeActions(on: selectedDay, today: today)
        let completed = isPast ? completedActions(on: selectedDay) : []
        let dayMemories = memories(on: selectedDay)

        return LazyVStack(alignment: .leading, spacing: 26) {
            if !exploration.isEmpty {
                HomeFeedSection(title: "Explore") {
                    ForEach(exploration, id: \.id) { task in
                        SoviaTaskCard(
                            task: task,
                            canStart: calendar.isDate(selectedDay, inSameDayAs: today),
                            showsFreeStart: task.isStartHere && !subscriptionAccess.starterIsCompleted
                        ) {
                            request(.task(task.id), isStartHere: task.isStartHere)
                        }
                    }
                }
            }

            if !inProgress.isEmpty {
                HomeFeedSection(title: "Active") {
                    HomeActiveActionsCard(items: inProgress, relativeTo: selectedDay)
                }
            }

            if !completed.isEmpty {
                HomeFeedSection(title: "Completed") {
                    ForEach(completed, id: \.persistentModelID) { item in
                        NavigationLink {
                            ActionDetailView(item: item)
                        } label: {
                            HomeCompletedActionCard(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !dayMemories.isEmpty {
                HomeFeedSection(title: "Memory") {
                    ForEach(dayMemories, id: \.persistentModelID) { entry in
                        NavigationLink {
                            MemoryDetailView(entry: entry)
                        } label: {
                            HomeMemoryCard(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var sessionActions: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    submittedPrompt = ""
                    request(.input(.speak), isStartHere: false)
                } label: {
                    actionLabel("Speak", icon: "mic")
                }
                .buttonStyle(.glass)

                Button {
                    submittedPrompt = ""
                    request(.input(.write), isStartHere: false)
                } label: {
                    actionLabel("Write", icon: "square.and.pencil")
                }
                .buttonStyle(.glass)
            }
            .buttonBorderShape(.capsule)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }

    private func actionLabel(_ title: LocalizedStringKey, icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
            Text(title)
                .font(.caption.weight(.medium))
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .padding(.vertical, 4)
    }

    private func request(_ action: HomePendingAction, isStartHere: Bool) {
        pendingAction = action
        Task {
            let decision = await subscriptionAccess.resolvedDecision(isStartHere: isStartHere)
            guard pendingAction == action else { return }
            switch decision {
            case .allow:
                pendingAction = nil
                perform(action)
            case .showPaywall:
                subscriptionAccess.presentPaywall()
            case .waitForSubscription:
                pendingAction = nil
            }
        }
    }

    private func perform(_ action: HomePendingAction) {
        switch action {
        case .task(let id):
            selectedSession = .task(id)
        case .input(let mode):
            inputMode = mode
        case .freeform(let prompt):
            selectedSession = .freeform(prompt)
        }
    }
}

private enum SessionInputMode: String, Identifiable, Hashable {
    case speak, write

    var id: String { rawValue }
    var title: String { self == .speak ? String(localized: "Speak") : String(localized: "Write") }
}

private struct SessionInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var speech = SpeechInput()
    @FocusState private var isFocused: Bool

    let mode: SessionInputMode
    let onSubmit: (String) -> Void

    private var trimmedText: String {
        speech.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Group {
                if mode == .speak && speech.isBusy {
                    SpeechRecordingView(speech: speech)
                        .transition(.opacity)
                } else {
                    textInput
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: speech.isBusy)
            .font(.title3)
            .lineSpacing(8)
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .safeAreaInset(edge: .bottom) { inputActions }
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Cancel")
                }
            }
            .task {
                if mode == .speak {
                    await speech.start()
                } else {
                    isFocused = true
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { speech.cancel() }
            }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
                speech.cancel()
            }
            .onDisappear { speech.cancel() }
        }
    }

    private var textInput: some View {
        @Bindable var speech = speech
        return ZStack(alignment: .topLeading) {
            if trimmedText.isEmpty {
                Text(mode == .speak ? String(localized: "Say what's on your mind…") : String(localized: "What's on your mind?"))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 5)
                    .padding(.top, 8)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $speech.transcript)
                .scrollContentBackground(.hidden)
                .textInputAutocapitalization(.sentences)
                .focused($isFocused)
                .allowsHitTesting(!speech.isBusy)
                .foregroundStyle(.primary)
                .accessibilityLabel("Your thoughts")
        }
    }

    private var inputActions: some View {
        VStack(spacing: 20) {
            if let message = speech.errorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if speech.needsSettings {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            } else if mode == .speak && !speech.isBusy {
                Text("Tap the text to edit, or keep speaking.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            GlassEffectContainer(spacing: 12) {
                if mode == .speak && speech.isBusy {
                    Button {
                        speech.finish()
                    } label: {
                        Label("Stop listening", systemImage: "stop.fill")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 24)
                            .frame(height: 48)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .disabled(!speech.isRecording)
                    .frame(maxWidth: .infinity)
                } else {
                    sessionActions
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 24)
    }

    private var sessionActions: some View {
        HStack(spacing: 16) {
            if mode == .speak {
                Button {
                    isFocused = false
                    Task { await speech.start() }
                } label: {
                    Image(systemName: "mic")
                        .font(.title3)
                        .frame(width: 48, height: 48)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Start listening")
            }

            Button {
                speech.cancel()
                onSubmit(trimmedText)
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "paperplane")
                    Text("Send")
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(trimmedText.isEmpty || speech.isBusy)
        }
    }
}

#if DEBUG
#Preview("App Store 1 · One step a day, find your way forward.") {
    NavigationStack { HomeView() }
        .environment(SubscriptionAccess.preview)
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Daily Reflection — completed") {
    let container = PreviewData.makeModelContainer()
    let completedAt = Date.now
    container.mainContext.insert(MemoryEntry(
        date: completedAt,
        title: "I can make progress without having every answer.",
        summary: "Today's actions reminded me that a small step and an honest conversation can be more useful than waiting for certainty.",
        category: .dailyReflection
    ))
    return NavigationStack { HomeView() }
        .environment(SubscriptionAccess.preview)
        .modelContainer(container)
}
#endif
