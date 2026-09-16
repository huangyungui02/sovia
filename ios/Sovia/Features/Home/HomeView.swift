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
    @State private var text = ""
    @FocusState private var isFocused: Bool

    let mode: ReflectionInputMode
    let onSubmit: (String) -> Void

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                if mode == .speak {
                    Text("Tap the microphone on your keyboard to dictate your thoughts, or type them directly.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                TextField("Ask yourself a braver question…", text: $text, axis: .vertical)
                    .textInputAutocapitalization(.sentences)
                    .lineLimit(5...10)
                    .focused($isFocused)
                Spacer()
            }
            .padding(24)
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start reflection") {
                        onSubmit(trimmedText)
                        dismiss()
                    }
                    .disabled(trimmedText.isEmpty)
                }
            }
            .task { isFocused = true }
        }
    }
}

#Preview {
    NavigationStack { HomeView() }
}
