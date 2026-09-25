import AVFoundation
import SwiftUI

enum SessionInputMode: String, Identifiable, Hashable {
    case speak, write

    var id: String { rawValue }
    var title: String { self == .speak ? String(localized: "Speak") : String(localized: "Write") }
}

struct SessionInputSheet: View {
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

