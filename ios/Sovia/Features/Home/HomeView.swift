import AVFoundation
import SwiftData
import SwiftUI

private enum HomeSession: Hashable {
    case daily
    case freeform(String)
}

struct HomeView: View {
    @Query(filter: #Predicate<MemoryEntry> { $0.kindRawValue == "dailyReflection" }, sort: \MemoryEntry.date, order: .reverse) private var dailyReflections: [MemoryEntry]
    @State private var submittedPrompt = ""
    @State private var selectedSession: HomeSession?
    @State private var inputMode: ReflectionInputMode?
    @State private var selectedDate = Calendar.current.startOfDay(for: Date.now)
    @State private var showsMentorSettings = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            ScrollView {
                HomeCalendarView(selectedDate: $selectedDate, today: timeline.date, completedDates: dailyReflections.map(\.date))
                    .padding(.horizontal, 28)

                DailyReflectionCard(
                    date: selectedDate,
                    isToday: Calendar.current.isDate(selectedDate, inSameDayAs: timeline.date),
                    completed: dailyReflections.first { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
                ) {
                    selectedSession = .daily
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
            case .daily:
                SessionView(
                    startingPrompt: String(localized: "Guide me through my daily reflection, one question at a time. Use my recent actions and reflections when relevant, and start by asking what feels most important to reflect on today."),
                    isDailyReflection: true
                )
            case .freeform(let prompt):
                SessionView(startingPrompt: prompt)
            }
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

private struct DailyReflectionCard: View {
    let date: Date
    let isToday: Bool
    let completed: MemoryEntry?
    let onStart: () -> Void

    var body: some View {
        if let completed {
            NavigationLink {
                MemoryDetailView(entry: completed)
            } label: {
                content(completed: completed)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.daily.completed")
        } else if isToday {
            content(completed: nil)
        } else {
            content(completed: nil)
                .accessibilityIdentifier("home.daily.empty")
        }
    }

    private func content(completed: MemoryEntry?) -> some View {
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
                        .accessibilityIdentifier("home.daily.result")
                } else {
                    Text("Daily Reflection")
                        .font(.system(.largeTitle, design: .serif).weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(isToday ? String(localized: "Pause, look back, and make room for what matters. One reflection each day.") : String(localized: "No reflection recorded for this day."))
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
                .accessibilityLabel("Begin today's reflection")
                .accessibilityIdentifier("home.daily.start")
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, minHeight: completed == nil && isToday ? 340 : nil, alignment: .leading)
        .glassEffect(.regular.interactive(completed != nil), in: .rect(cornerRadius: 28))
        .contentShape(RoundedRectangle(cornerRadius: 28))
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

#Preview("Daily Reflection") {
    NavigationStack { HomeView() }
        .modelContainer(PreviewData.makeModelContainer())
}

#Preview("Daily Reflection — completed") {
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
