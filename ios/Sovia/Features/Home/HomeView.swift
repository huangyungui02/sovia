import AVFoundation
import SwiftUI

struct HomeView: View {
    @State private var submittedPrompt = ""
    @State private var isSessionPresented = false
    @State private var inputMode: ReflectionInputMode?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                greeting
                promptList
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) { reflectionActions }
        .navigationTitle("Sovia")
        .sheet(item: $inputMode, onDismiss: {
            if !submittedPrompt.isEmpty {
                isSessionPresented = true
            }
        }) { mode in
            ReflectionInputSheet(mode: mode) { prompt in
                submittedPrompt = prompt
            }
        }
        .navigationDestination(isPresented: $isSessionPresented) {
            SessionView(startingPrompt: submittedPrompt)
        }
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Good morning.")
                .font(.title3.weight(.semibold))
            Text("What would you like to explore today?")
                .foregroundStyle(.secondary)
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
                    submittedPrompt = String(localized: "Guide me through today's reflection, one question at a time. Start with something that mattered most to me today.")
                    isSessionPresented = true
                } label: {
                    actionLabel("Reflection", icon: "sparkles")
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

    private var promptList: some View {
        VStack(spacing: 0) {
            ForEach(ExplorationPrompt.samples) { prompt in
                NavigationLink {
                    SessionView(startingPrompt: prompt.localizedTitle)
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: prompt.icon)
                            .frame(width: 20)
                        Text(prompt.localizedTitle)
                            .font(.subheadline)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                }
                if prompt.id != ExplorationPrompt.samples.last?.id {
                    Divider().padding(.leading, 47)
                }
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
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

#Preview {
    NavigationStack { HomeView() }
}
