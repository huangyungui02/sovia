import SwiftUI

extension SessionView {
    @ViewBuilder
    func conversation(proxy: ScrollViewProxy) -> some View {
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

    var retryControl: some View {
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

    func revealInput(using proxy: ScrollViewProxy) {
        guard isNoteFocused else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo(inputID, anchor: .bottom)
        }
    }

    var controls: some View {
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

}
