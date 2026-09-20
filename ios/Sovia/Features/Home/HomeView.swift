import AVFoundation
import SwiftData
import SwiftUI

private enum HomeSession: Hashable {
    case task(UUID)
    case freeform(String)
}

struct HomeView: View {
    @Query(sort: \MemoryEntry.date, order: .reverse) private var memories: [MemoryEntry]
    @Query(sort: \SoviaTask.createdAt) private var tasks: [SoviaTask]
    @State private var submittedPrompt = ""
    @State private var selectedSession: HomeSession?
    @State private var inputMode: ReflectionInputMode?
    @State private var selectedDate = Calendar.current.startOfDay(for: Date.now)
    @State private var showsMentorSettings = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            ScrollView {
                HomeCalendarView(selectedDate: $selectedDate, today: timeline.date, completedDates: memoriesWithTasks.map(\.date))
                    .padding(.horizontal, 28)

                LazyVStack(spacing: 16) {
                    ForEach(taskOccurrences(on: selectedDate, today: timeline.date), id: \.task.id) { occurrence in
                        SoviaTaskCard(
                            task: occurrence.task,
                            date: selectedDate,
                            isToday: Calendar.current.isDate(selectedDate, inSameDayAs: timeline.date),
                            completed: occurrence.memory
                        ) {
                            selectedSession = .task(occurrence.task.id)
                        }
                    }
                }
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
        .safeAreaInset(edge: .bottom) { reflectionActions }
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
                selectedSession = .freeform(submittedPrompt)
            }
        }) { mode in
            ReflectionInputSheet(mode: mode) { prompt in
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
    }

    private var memoriesWithTasks: [MemoryEntry] {
        memories.filter { $0.soviaTaskID != nil || $0.kindRawValue == MemoryKind.dailyReflection.rawValue }
    }

    private func taskOccurrences(on date: Date, today: Date) -> [(task: SoviaTask, memory: MemoryEntry?)] {
        tasks
            .filter { $0.occurs(on: date, today: today) }
            .sorted { lhs, rhs in
                cadenceOrder(lhs.cadence) < cadenceOrder(rhs.cadence)
            }
            .map { task in
                let completion = memories.first { memory in
                    guard Calendar.current.isDate(memory.date, inSameDayAs: date) else { return false }
                    if memory.soviaTaskID == task.id { return true }
                    return task.cadence == .daily && memory.soviaTaskID == nil
                        && memory.kindRawValue == MemoryKind.dailyReflection.rawValue
                }
                return (task, completion)
            }
    }

    private func cadenceOrder(_ cadence: TaskCadence) -> Int {
        switch cadence {
        case .oneTime: 0
        case .daily: 1
        case .weekly: 2
        case .monthly: 3
        case .yearly: 4
        }
    }

    private var reflectionActions: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    submittedPrompt = ""
                    inputMode = .speak
                } label: {
                    actionLabel("Speak", icon: "mic")
                }
                .buttonStyle(.glass)

                Button {
                    submittedPrompt = ""
                    inputMode = .write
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
}

private struct SoviaTaskCard: View {
    let task: SoviaTask
    let date: Date
    let isToday: Bool
    let completed: MemoryEntry?
    let onStart: () -> Void

    var body: some View {
        if let completed {
            NavigationLink {
                MemoryDetailView(entry: completed)
            } label: {
                content
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.task.completed")
        } else if isToday {
            content
        } else {
            content
                .accessibilityIdentifier("home.task.empty")
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 14) {
                if let completed {
                    Text(completed.title)
                        .font(.system(.title, design: .serif).weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(completed.summary)
                        .font(.body)
                        .lineSpacing(6)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("home.task.result.\(task.cadenceRawValue)")
                } else {
                    Text(task.displayTitle)
                        .font(.system(.largeTitle, design: .serif).weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(isToday ? taskDescription : String(localized: "No result recorded for this task."))
                        .font(.body)
                        .lineSpacing(6)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            if completed == nil && isToday {
                Spacer(minLength: 12)

                Button(action: onStart) {
                    Image(systemName: "play")
                        .font(.system(size: 20, weight: .regular))
                        .foregroundStyle(.primary.opacity(0.75))
                        .frame(width: 48, height: 48)
                        .overlay {
                            Circle()
                                .strokeBorder(.primary.opacity(0.75), lineWidth: 0.75)
                                .allowsHitTesting(false)
                        }
                        .frame(width: 56, height: 56)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Begin this task"))
                .accessibilityIdentifier("home.task.start.\(task.cadenceRawValue)")
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, minHeight: completed == nil && isToday ? 340 : nil, alignment: .leading)
        .glassEffect(.regular.interactive(completed != nil), in: .rect(cornerRadius: 28))
        .contentShape(RoundedRectangle(cornerRadius: 28))
    }

    private var taskDescription: String {
        switch task.cadence {
        case .oneTime:
            String(localized: "Take a little time to explore this part of yourself with Sovia.")
        case .daily:
            String(localized: "What happened today? How are you right now?")
        case .weekly:
            String(localized: "What kept showing up this week?")
        case .monthly:
            String(localized: "What has been changing for you lately?")
        case .yearly:
            String(localized: "Who have you become over the past year?")
        }
    }
}

private enum ReflectionInputMode: String, Identifiable {
    case speak, write

    var id: String { rawValue }
    var title: String { self == .speak ? String(localized: "Speak") : String(localized: "Write") }
}

private struct ReflectionInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var speech = SpeechInput()
    @FocusState private var isFocused: Bool

    let mode: ReflectionInputMode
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
                    reflectionActions
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 24)
    }

    private var reflectionActions: some View {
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
                    Image(systemName: "arrow.right")
                    Text("Start reflection")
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

#Preview("Check-in") {
    NavigationStack { HomeView() }
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Check-in — completed") {
    let container = PreviewData.makeModelContainer()
    let completedAt = Date.now
    container.mainContext.insert(MemoryEntry(
        date: completedAt,
        title: "I can make progress without having every answer.",
        summary: "Today's actions reminded me that a small step and an honest conversation can be more useful than waiting for certainty.",
        kind: .dailyReflection
    ))
    return NavigationStack { HomeView() }
        .modelContainer(container)
}
