import SwiftUI

struct HomeView: View {
    @State private var explorationText = ""
    @State private var submittedPrompt = ""
    @State private var isSessionPresented = false
    @State private var selectedLens: ReflectionLens?
    @FocusState private var isExplorationFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                greeting
                explorationInput
                promptList
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .navigationTitle("Sovia")
        .navigationDestination(isPresented: $isSessionPresented) {
            SessionView(lens: .samples[0], startingPrompt: submittedPrompt)
        }
        .navigationDestination(item: $selectedLens) { lens in
            SessionView(lens: lens)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ForEach(ReflectionLens.samples) { lens in
                        Button {
                            selectedLens = lens
                        } label: {
                            Label(lens.localizedTitle, systemImage: lens.icon)
                        }
                    }
                } label: {
                    Label("Different lenses", systemImage: "camera.filters")
                }
            }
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

    private var explorationInput: some View {
        ZStack(alignment: .bottomTrailing) {
            TextField("Ask yourself a braver question…", text: $explorationText, axis: .vertical)
                .textInputAutocapitalization(.sentences)
                .lineLimit(3...)
                .submitLabel(.go)
                .onSubmit(startSession)
                .focused($isExplorationFocused)
                .padding(.trailing, 44)

            Button(action: startSession) {
                Image(systemName: "arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(width: 32, height: 32)
                    .background(Color.primary, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(trimmedExplorationText.isEmpty)
            .opacity(trimmedExplorationText.isEmpty ? 0.35 : 1)
        }
        .padding(14)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.primary.opacity(isExplorationFocused ? 0.42 : 0.16), lineWidth: 1)
        }
        .animation(.easeOut(duration: 0.18), value: isExplorationFocused)
    }

    private var trimmedExplorationText: String {
        explorationText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func startSession() {
        guard !trimmedExplorationText.isEmpty else { return }
        submittedPrompt = trimmedExplorationText
        isSessionPresented = true
    }

    private var promptList: some View {
        VStack(spacing: 0) {
            ForEach(ExplorationPrompt.samples) { prompt in
                NavigationLink {
                    SessionView(lens: .samples[0], startingPrompt: prompt.localizedTitle)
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

#Preview {
    NavigationStack { HomeView() }
}
