import SwiftUI

struct SessionView: View {
    let lens: ReflectionLens
    var startingPrompt: String?
    @State private var selectedAnswer: String?
    @State private var note = ""
    @State private var step = 2
    @State private var finished = false

    private let prompt = SessionPrompt.firstPrinciples

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                artwork
                progress
                if finished { completion }
                else { question }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 110)
        }
        .safeAreaInset(edge: .bottom) { controls }
        .navigationTitle(lens.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var artwork: some View {
        ZStack(alignment: .bottomLeading) {
            MountainArtwork(palette: lens.artwork).frame(height: 150)
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(lens.title).font(.title3.weight(.semibold))
                Text(lens.subtitle).font(.subheadline)
            }
            .foregroundStyle(.white)
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.top, 6)
    }

    private var progress: some View {
        HStack(spacing: 12) {
            ProgressView(value: Double(step), total: 6)
            Text("\(step) / 6")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(startingPrompt ?? prompt.eyebrow)
                .font(.subheadline)
            Text(prompt.question)
                .font(.title2.weight(.semibold))
            Text(prompt.context)
                .font(.body)
                .foregroundStyle(.secondary)
                .lineSpacing(4)
            ForEach(prompt.options, id: \.self) { option in
                answerButton(option)
            }
            HStack(spacing: 10) {
                Image(systemName: "pencil")
                TextField("Share my own thoughts…", text: $note, axis: .vertical)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(.background, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color(.separator)))
        }
    }

    private func answerButton(_ answer: String) -> some View {
        Button {
            selectedAnswer = answer
        } label: {
            HStack {
                Text(answer)
                Spacer()
                if selectedAnswer == answer { Image(systemName: "checkmark") }
            }
            .font(.subheadline)
            .foregroundStyle(selectedAnswer == answer ? Color.white : Color.primary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(selectedAnswer == answer ? Color.black : Color.clear, in: Capsule())
            .overlay(Capsule().stroke(Color(.separator)))
        }
    }

    private var completion: some View {
        ContentUnavailableView {
            Label("A useful thought", systemImage: "sparkles")
        } description: {
            Text("You chose clarity over certainty. This reflection is ready to become an action.")
        }
    }

    private var controls: some View {
        HStack {
            Button("Skip") {
                if step < 6 { step += 1 } else { finished = true }
            }
            .foregroundStyle(.secondary)
            Spacer()
            Button {
                if step < 6 { step += 1 } else { finished = true }
                selectedAnswer = nil
                note = ""
            } label: {
                Label(step == 6 ? "Finish" : "Next", systemImage: "arrow.right")
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }
}
