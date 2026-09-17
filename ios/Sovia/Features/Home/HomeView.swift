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
    @Environment(\.colorScheme) private var colorScheme

    let date: Date
    let isToday: Bool
    let completed: MemoryEntry?
    let onStart: () -> Void

    var body: some View {
        if let completed {
            content(completed: completed)
                .accessibilityIdentifier("home.daily.completed")
        } else if isToday {
            Button(action: onStart) {
                content(completed: nil)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.daily.start")
        } else {
            content(completed: nil)
                .accessibilityIdentifier("home.daily.empty")
        }
    }

    private func content(completed: MemoryEntry?) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .center) {
                Text(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: completed == nil ? "sun.max" : "checkmark.circle.fill")
                    .font(.title2)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("Daily Reflection")
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if let completed {
                    Text(completed.title)
                        .font(.headline)
                    Text(completed.summary)
                        .font(.body)
                        .lineSpacing(6)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("home.daily.result")
                } else {
                    Text(isToday ? String(localized: "Pause, look back, and make room for what matters. One reflection each day.") : String(localized: "No reflection recorded for this day."))
                        .font(.body)
                        .lineSpacing(6)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 12)

            if let completed {
                VStack(alignment: .leading, spacing: 8) {
                    Label(isToday ? String(localized: "Completed today") : String(localized: "Reflection completed"), systemImage: "checkmark")
                        .font(.subheadline.weight(.semibold))
                    Text(completed.date, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if isToday {
                        Text("Your next daily reflection opens tomorrow.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } else if isToday {
                HStack {
                    Text("Begin today's reflection")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, minHeight: 360, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 28)
                .fill(.ultraThinMaterial)
                .opacity(0.5)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(
                    colorScheme == .dark
                        ? Color.white.opacity(0.08)
                        : Color.black.opacity(0.035),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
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
        @Bindable var speech = speech
        NavigationStack {
            ZStack(alignment: .topLeading) {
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
            } else if mode == .speak {
                Text(voiceStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 16) {
                    if mode == .speak {
                        Button {
                            isFocused = false
                            if speech.isRecording {
                                speech.finish()
                            } else {
                                Task { await speech.start() }
                            }
                        } label: {
                            Group {
                                if speech.isPreparing || speech.isFinishing {
                                    ProgressView()
                                } else {
                                    Image(systemName: speech.isRecording ? "stop.fill" : "mic")
                                        .font(.title3)
                                }
                            }
                            .frame(width: 48, height: 48)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .disabled(speech.isPreparing || speech.isFinishing)
                        .accessibilityLabel(speech.isRecording ? String(localized: "Stop listening") : String(localized: "Start listening"))
                    }

                    Button {
                        speech.cancel()
                        onSubmit(trimmedText)
                        dismiss()
                    } label: {
                        HStack {
                            Text("Start reflection")
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .frame(height: 48)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .disabled(trimmedText.isEmpty || speech.isBusy)
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 24)
    }

    private var voiceStatus: String {
        if speech.isPreparing { return String(localized: "Preparing voice input…") }
        if speech.isFinishing { return String(localized: "Finishing transcription…") }
        if speech.isRecording { return String(localized: "Listening…") }
        return String(localized: "Tap the text to edit, or keep speaking.")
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
