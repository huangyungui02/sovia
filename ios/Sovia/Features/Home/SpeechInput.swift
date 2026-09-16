import AVFoundation
import Observation
import Speech

@MainActor
@Observable
final class SpeechInput {
    var transcript = ""
    private(set) var isRecording = false
    private(set) var isPreparing = false
    private(set) var isFinishing = false
    private(set) var errorMessage: String?
    private(set) var needsSettings = false

    var isBusy: Bool { isPreparing || isRecording || isFinishing }

    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var recognitionTask: SFSpeechRecognitionTask?
    @ObservationIgnored private var recognizer: SFSpeechRecognizer?
    @ObservationIgnored private var finishTimeout: Task<Void, Never>?
    @ObservationIgnored private var sessionID = UUID()
    @ObservationIgnored private var prefix = ""
    @ObservationIgnored private var ownsAudioSession = false

    static func recognitionLocale(language: String) -> Locale {
        Locale(identifier: language.hasPrefix("zh") ? "zh-CN" : "en-US")
    }

    func start() async {
        guard !isBusy else { return }
        cancel()
        let id = sessionID
        isPreparing = true
        errorMessage = nil
        needsSettings = false
        defer { if sessionID == id { isPreparing = false } }

        let authorization = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard !Task.isCancelled, sessionID == id else { return }
        guard authorization == .authorized else {
            needsSettings = authorization == .denied
            errorMessage = String(localized: "Allow speech recognition in Settings to use voice input. You can also type your thoughts.")
            return
        }
        let microphoneAllowed = await AVAudioApplication.requestRecordPermission()
        guard !Task.isCancelled, sessionID == id else { return }
        guard microphoneAllowed else {
            needsSettings = true
            errorMessage = String(localized: "Allow microphone access in Settings to use voice input. You can also type your thoughts.")
            return
        }

        let language = Bundle.main.preferredLocalizations.first ?? "en"
        guard let recognizer = SFSpeechRecognizer(locale: Self.recognitionLocale(language: language)),
              recognizer.isAvailable else {
            errorMessage = String(localized: "Speech recognition is unavailable. Check your connection and try again, or type your thoughts.")
            return
        }

        do {
            self.recognizer = recognizer
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true)
            ownsAudioSession = true

            let audioEngine = AVAudioEngine()
            let input = audioEngine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                cancel()
                errorMessage = String(localized: "No microphone is available. You can type your thoughts instead.")
                return
            }
            let audioRequest = SFSpeechAudioBufferRecognitionRequest()
            audioRequest.shouldReportPartialResults = true
            // Prefer local recognition where supported; Apple may process other languages online.
            audioRequest.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
            prefix = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            request = audioRequest
            engine = audioEngine
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                audioRequest.append(buffer)
            }
            recognitionTask = recognizer.recognitionTask(with: audioRequest) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let isFinal = result?.isFinal ?? false
                let failed = error != nil
                Task { @MainActor [weak self] in
                    guard let self, self.sessionID == id else { return }
                    if let text {
                        self.applyRecognitionText(text)
                    }
                    if isFinal || failed {
                        let wasFinishing = self.isFinishing
                        self.cancel()
                        if failed && !isFinal && !wasFinishing {
                            self.errorMessage = String(localized: "Speech recognition stopped. Try again, or edit the text below.")
                        }
                    }
                }
            }
            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true
        } catch {
            cancel()
            errorMessage = String(localized: "Couldn't start voice input. Try again, or type your thoughts.")
        }
    }

    func applyRecognitionText(_ text: String) {
        // An empty final result must not erase a valid partial transcription.
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        transcript = prefix.isEmpty ? text : prefix + "\n" + text
    }

    func finish() {
        guard isRecording else { return }
        stopMicrophone()
        isRecording = false
        isFinishing = true
        request?.endAudio()
        let id = sessionID
        finishTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            guard let self, self.sessionID == id else { return }
            self.cancel()
        }
    }

    func cancel() {
        sessionID = UUID()
        finishTimeout?.cancel()
        finishTimeout = nil
        stopMicrophone()
        request?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognizer = nil
        request = nil
        isRecording = false
        isPreparing = false
        isFinishing = false
    }

    private func stopMicrophone() {
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            self.engine = nil
        }
        if ownsAudioSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            ownsAudioSession = false
        }
    }
}
