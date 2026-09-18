import AVFoundation
import Accelerate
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
    private(set) var audioLevels: [VoiceLevelSample] = []
    private(set) var recordingStartedAt: Date?

    var isBusy: Bool { isPreparing || isRecording || isFinishing }

    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var analyzer: SpeechAnalyzer?
    @ObservationIgnored private var audioContinuation: AsyncThrowingStream<AnalyzerInput, Error>.Continuation?
    @ObservationIgnored private var resultsTask: Task<Void, Never>?
    @ObservationIgnored private var finishTask: Task<Void, Never>?
    @ObservationIgnored private var meteringTask: Task<Void, Never>?
    @ObservationIgnored private var levelContinuation: AsyncStream<Float>.Continuation?
    @ObservationIgnored private var sessionID = UUID()
    @ObservationIgnored private var prefix = ""
    @ObservationIgnored private var recognizedText = ""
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

        let microphoneAllowed = await AVAudioApplication.requestRecordPermission()
        guard !Task.isCancelled, sessionID == id else { return }
        guard microphoneAllowed else {
            needsSettings = true
            errorMessage = String(localized: "Allow microphone access in Settings to use voice input. You can also type your thoughts.")
            return
        }

        do {
            let language = Bundle.main.preferredLocalizations.first ?? "en"
            let preferredLocale = Self.recognitionLocale(language: language)
            let module: any SpeechModule
            let locale: Locale
            if SpeechTranscriber.isAvailable,
               let supported = await SpeechTranscriber.supportedLocale(equivalentTo: preferredLocale) {
                try checkSession(id)
                locale = supported
                let transcriber = SpeechTranscriber(
                    locale: locale, transcriptionOptions: [],
                    reportingOptions: [], attributeOptions: []
                )
                module = transcriber
                resultsTask = readResults(transcriber.results, sessionID: id) { String($0.text.characters) }
            } else if let supported = await DictationTranscriber.supportedLocale(equivalentTo: preferredLocale) {
                try checkSession(id)
                locale = supported
                let transcriber = DictationTranscriber(
                    locale: locale, contentHints: [], transcriptionOptions: [.punctuation],
                    reportingOptions: [], attributeOptions: []
                )
                module = transcriber
                resultsTask = readResults(transcriber.results, sessionID: id) { String($0.text.characters) }
            } else {
                guard sessionID == id else { return }
                errorMessage = String(localized: "Speech recognition is unavailable. Check your connection and try again, or type your thoughts.")
                return
            }

            try await AssetInventory.reserve(locale: locale)
            try checkSession(id)
            if let installation = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
                try await installation.downloadAndInstall()
            }
            try checkSession(id)

            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true)
            ownsAudioSession = true

            let audioEngine = AVAudioEngine()
            let input = audioEngine.inputNode
            let inputFormat = input.outputFormat(forBus: 0)
            guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
                throw SpeechAudioConverter.ConversionError.unavailableFormat
            }
            guard let analysisFormat = await SpeechAnalyzer.bestAvailableAudioFormat(
                compatibleWith: [module], considering: inputFormat
            ) else {
                throw SpeechAudioConverter.ConversionError.unavailableFormat
            }
            try checkSession(id)
            let converter = try SpeechAudioConverter(from: inputFormat, to: analysisFormat)
            let (audioStream, continuation) = AsyncThrowingStream<AnalyzerInput, Error>.makeStream()
            let speechAnalyzer = SpeechAnalyzer(modules: [module])
            analyzer = speechAnalyzer
            audioContinuation = continuation
            try await speechAnalyzer.prepareToAnalyze(in: analysisFormat)
            try checkSession(id)
            try await speechAnalyzer.start(inputSequence: audioStream)
            try checkSession(id)

            prefix = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            let (levels, levelSink) = AsyncStream<Float>.makeStream(bufferingPolicy: .bufferingNewest(1))
            levelContinuation = levelSink
            meteringTask = Task { [weak self] in
                for await level in levels {
                    guard !Task.isCancelled, let self, self.sessionID == id else { return }
                    self.appendAudioLevel(level)
                    do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                }
            }
            engine = audioEngine
            input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { buffer, _ in
                levelSink.yield(VoiceMeter.level(in: buffer))
                do {
                    let converted = try converter.convert(buffer)
                    if converted.frameLength > 0 {
                        continuation.yield(AnalyzerInput(buffer: converted))
                    }
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            audioEngine.prepare()
            try audioEngine.start()
            recordingStartedAt = .now
            isRecording = true
        } catch {
            guard sessionID == id else { return }
            cancel()
            if error is CancellationError { return }
            errorMessage = String(localized: "Couldn't start voice input. Try again, or type your thoughts.")
        }
    }

    private func checkSession(_ id: UUID) throws {
        try Task.checkCancellation()
        guard sessionID == id else { throw CancellationError() }
    }

    private func readResults<Results: AsyncSequence & Sendable>(
        _ results: Results, sessionID id: UUID,
        text: @escaping @Sendable (Results.Element) -> String
    ) -> Task<Void, Never> where Results.Element: SpeechModuleResult & Sendable {
        Task { [weak self] in
            do {
                for try await result in results {
                    guard !Task.isCancelled, let self, self.sessionID == id else { return }
                    self.appendFinalRecognitionText(text(result))
                }
            } catch {
                guard !Task.isCancelled, let self, self.sessionID == id else { return }
                self.cancel()
                self.errorMessage = String(localized: "Speech recognition stopped. Try again, or edit the text below.")
            }
        }
    }

    func appendFinalRecognitionText(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        // Volatile results are disabled; final phrases arrive in order and are not revised.
        recognizedText += text
    }

    private func publishRecognitionText() {
        guard !recognizedText.isEmpty else { return }
        transcript = prefix.isEmpty ? recognizedText : prefix + "\n" + recognizedText
    }

    private func appendAudioLevel(_ level: Float) {
        let previous = audioLevels.last?.level ?? 0
        let smoothing: Float = level > previous ? 0.7 : 0.25
        let smoothed = previous + (level - previous) * smoothing
        audioLevels.append(VoiceLevelSample(date: .now, level: smoothed))
        if audioLevels.count > 200 { audioLevels.removeFirst(audioLevels.count - 200) }
    }

    func finish() {
        guard isRecording, let analyzer else { return }
        stopMicrophone()
        isRecording = false
        isFinishing = true
        audioContinuation?.finish()
        audioContinuation = nil
        let id = sessionID
        let results = resultsTask
        finishTask = Task { [weak self] in
            do {
                try await analyzer.finalizeAndFinishThroughEndOfInput()
                await results?.value
                guard !Task.isCancelled, let self, self.sessionID == id else { return }
                self.cancel()
            } catch {
                guard !Task.isCancelled, let self, self.sessionID == id else { return }
                self.cancel()
                self.errorMessage = String(localized: "Speech recognition stopped. Try again, or edit the text below.")
            }
        }
    }

    func cancel() {
        publishRecognitionText()
        sessionID = UUID()
        finishTask?.cancel()
        finishTask = nil
        resultsTask?.cancel()
        resultsTask = nil
        stopMicrophone()
        audioContinuation?.finish()
        audioContinuation = nil
        if let analyzer {
            Task { await analyzer.cancelAndFinishNow() }
        }
        analyzer = nil
        recognizedText = ""
        audioLevels.removeAll()
        recordingStartedAt = nil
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
        levelContinuation?.finish()
        levelContinuation = nil
        meteringTask?.cancel()
        meteringTask = nil
        if ownsAudioSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            ownsAudioSession = false
        }
    }
}

nonisolated struct VoiceLevelSample: Sendable {
    let date: Date
    let level: Float
}

nonisolated enum VoiceMeter {
    static func level(in buffer: AVAudioPCMBuffer) -> Float {
        guard buffer.frameLength > 0, let samples = buffer.floatChannelData else { return 0 }
        var rms: Float = 0
        let stride = buffer.format.isInterleaved ? vDSP_Stride(buffer.format.channelCount) : 1
        vDSP_rmsqv(samples[0], stride, &rms, vDSP_Length(buffer.frameLength))
        let decibels = 20 * log10(max(rms, 0.000_001))
        return min(1, max(0, (decibels + 55) / 45))
    }
}

// AVAudioEngine calls a single tap serially; its converter is confined to that audio thread.
nonisolated final class SpeechAudioConverter: @unchecked Sendable {
    enum ConversionError: Error {
        case unavailableFormat
        case conversionFailed
    }

    private let converter: AVAudioConverter

    init(from inputFormat: AVAudioFormat, to outputFormat: AVAudioFormat) throws {
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else {
            throw ConversionError.unavailableFormat
        }
        self.converter = converter
    }

    func convert(_ buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
        let capacity = AVAudioFrameCount(ceil(
            Double(buffer.frameLength) * converter.outputFormat.sampleRate / buffer.format.sampleRate
        ))
        guard let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: capacity) else {
            throw ConversionError.conversionFailed
        }
        var suppliedInput = false
        var error: NSError?
        // AVAudioConverter invokes this input block synchronously on the tap's thread.
        nonisolated(unsafe) let inputBuffer = buffer
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            guard !suppliedInput else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            suppliedInput = true
            inputStatus.pointee = .haveData
            return inputBuffer
        }
        if status == .error {
            if let error { throw error }
            throw ConversionError.conversionFailed
        }
        return output
    }
}
