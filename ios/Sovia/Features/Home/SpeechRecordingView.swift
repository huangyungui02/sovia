import SwiftUI

struct SpeechRecordingView: View {
    let speech: SpeechInput

    var body: some View {
        SpeechRecordingContent(
            samples: speech.audioLevels, isPreparing: speech.isPreparing,
            isRecording: speech.isRecording, isFinishing: speech.isFinishing,
            recordingStartedAt: speech.recordingStartedAt
        )
    }
}

struct SpeechRecordingContent: View {
    let samples: [VoiceLevelSample]
    let isPreparing: Bool
    let isRecording: Bool
    let isFinishing: Bool
    let recordingStartedAt: Date?

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            Image(systemName: "mic")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(.secondary)
                .frame(width: 64, height: 64)
                .background(.primary.opacity(0.035), in: Circle())
                .accessibilityHidden(true)

            Text(isFinishing ? String(localized: "Finishing transcription…") : String(localized: "Say what's on your mind…"))
                .font(.system(.title2, design: .serif))
                .multilineTextAlignment(.center)
                .padding(.top, 28)

            Text("Your words will appear when you stop recording.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(maxWidth: 280)
                .padding(.top, 12)

            RecordingWaveform(samples: samples, isRecording: isRecording)
                .frame(height: 112)
                .padding(.top, 32)
                .padding(.bottom, 24)

            HStack(spacing: 8) {
                if isPreparing || isFinishing {
                    ProgressView()
                        .controlSize(.small)
                    Text(isFinishing ? String(localized: "Finishing transcription…") : String(localized: "Preparing voice input…"))
                } else {
                    Circle()
                        .fill(.primary.opacity(0.55))
                        .frame(width: 5, height: 5)
                    Text("Listening…")
                    if let startedAt = recordingStartedAt {
                        Text(verbatim: "·")
                            .foregroundStyle(.tertiary)
                        Text(startedAt, style: .timer)
                            .monospacedDigit()
                            .fixedSize()
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Spacer(minLength: 40)
        }
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("speech.recording")
    }
}

private struct RecordingWaveform: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let samples: [VoiceLevelSample]
    let isRecording: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isRecording || reduceMotion)) { timeline in
            Canvas { context, size in
                let center = size.height / 2
                let endX = size.width - 12
                let referenceDate = isRecording && !reduceMotion ? timeline.date : samples.last?.date ?? timeline.date

                // Quiet audio stays a fine dotted line; actual speech adds height to the trace.
                for x in stride(from: 0.0, through: endX, by: 4.5) {
                    let dot = CGRect(x: x, y: center - 1, width: 2, height: 2)
                    context.fill(Path(ellipseIn: dot), with: .color(.primary.opacity(0.1)))
                }

                for (index, sample) in samples.enumerated() {
                    let x: CGFloat
                    if reduceMotion {
                        x = endX - CGFloat(samples.count - index - 1) * 4.5
                    } else {
                        x = endX - referenceDate.timeIntervalSince(sample.date) * 45
                    }
                    guard x >= 0, x <= size.width else { continue }
                    let height = 3 + CGFloat(pow(sample.level, 1.4)) * (size.height - 14)
                    let bar = CGRect(x: x, y: center - height / 2, width: 1.5, height: height)
                    let opacity = 0.25 + 0.5 * (x / size.width)
                    context.fill(
                        Path(roundedRect: bar, cornerRadius: 0.75),
                        with: .color(.primary.opacity(opacity))
                    )
                }
            }
        }
        .mask {
            LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12), .init(color: .black, location: 1)],
                startPoint: .leading, endPoint: .trailing
            )
        }
        .accessibilityLabel("Microphone audio level")
    }
}

#Preview("Voice waveform") {
    let now = Date.now
    let samples = (0..<80).map { index in
        let phase = Double(index)
        let envelope = Float(max(0, sin(phase * 0.17)))
        let variation = Float(0.3 + 0.35 * abs(sin(phase * 0.7)))
        let date = now.addingTimeInterval(Double(index - 79) * 0.05)
        return VoiceLevelSample(date: date, level: envelope * variation)
    }
    RecordingWaveform(samples: samples, isRecording: false)
        .frame(height: 112)
        .padding(28)
}
