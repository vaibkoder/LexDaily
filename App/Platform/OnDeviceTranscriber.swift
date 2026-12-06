import Foundation
import Observation
import Speech
import AVFoundation

/// Dictation that never leaves the iPhone. Uses `SFSpeechRecognizer` with `requiresOnDeviceRecognition`
/// always on; if no recognizer on this device can run on-device, or a permission is denied, it says so and
/// does nothing else: there is NO server fallback (that would add Apple as an external processor) and
/// audio is never written to disk (buffers go straight to the recognizer).
@Observable final class OnDeviceTranscriber {
    enum State: Equatable {
        case idle
        case starting
        case listening
        /// Dictation can't run here (no on-device recognizer, permission denied, or the engine failed).
        case unavailable
    }

    static let unavailableCopy = "Dictation isn't available on this iPhone — type your note instead."

    private(set) var state: State = .idle

    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var onText: ((String) -> Void)?
    /// Bumped on every start/stop so late recognizer callbacks from a finished session are ignored.
    @ObservationIgnored private var generation = 0

    var isListening: Bool { state == .listening || state == .starting }

    /// Starts a dictation session; `onText` receives the whole transcript so far (partial results replace
    /// the previous partial). Tap again (`stop()`) to finish.
    func start(onText: @escaping (String) -> Void) async {
        guard !isListening else { return }
        state = .starting
        generation += 1
        let mine = generation
        self.onText = onText

        guard let recognizer = Self.onDeviceRecognizer(), recognizer.isAvailable,
              await Self.requestPermissions() else {
            fail(mine)
            return
        }
        guard mine == generation, state == .starting else { return }   // stopped while the prompts were up
        do {
            try begin(with: recognizer, generation: mine)
            state = .listening
            NSLog("[Vet] dictation started (on-device)")
        } catch {
            NSLog("[Vet] dictation failed to start: %@", String(describing: error))
            teardown()
            fail(mine)
        }
    }

    func stop() {
        guard state != .idle, state != .unavailable else { return }
        generation += 1
        teardown()
        state = .idle
    }

    /// DEBUG `-screen VET:dictation-off`: shows the unavailable copy without touching the microphone.
    func markUnavailableForPreview() { state = .unavailable }

    // MARK: - Session

    private func begin(with recognizer: SFSpeechRecognizer, generation mine: Int) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true   // never relaxed
        self.request = request

        let engine = AVAudioEngine()
        self.engine = engine
        Self.installTap(on: engine.inputNode, feeding: request)
        engine.prepare()
        try engine.start()

        task = Self.startTask(recognizer: recognizer, request: request) { [weak self] text, finished in
            Task { @MainActor in self?.received(text, finished: finished, generation: mine) }
        }
    }

    private func received(_ text: String?, finished: Bool, generation mine: Int) {
        guard mine == generation else { return }
        if let text { onText?(text) }
        if finished { stop() }
    }

    private func fail(_ mine: Int) {
        guard mine == generation else { return }
        state = .unavailable
        onText = nil
    }

    private func teardown() {
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        engine = nil
        request = nil
        task = nil
        onText = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Off-main helpers (their callbacks run on audio / recognizer threads)

    /// The first of en-SG, en-GB, en-US whose recognizer can run on-device.
    nonisolated private static func onDeviceRecognizer() -> SFSpeechRecognizer? {
        for id in ["en-SG", "en-GB", "en-US"] {
            if let r = SFSpeechRecognizer(locale: Locale(identifier: id)), r.supportsOnDeviceRecognition { return r }
        }
        return nil
    }

    nonisolated private static func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    nonisolated private static func installTap(on node: AVAudioInputNode, feeding request: SFSpeechAudioBufferRecognitionRequest) {
        node.installTap(onBus: 0, bufferSize: 1024, format: node.outputFormat(forBus: 0)) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func startTask(recognizer: SFSpeechRecognizer, request: SFSpeechAudioBufferRecognitionRequest,
                                              deliver: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            deliver(result?.bestTranscription.formattedString, error != nil || (result?.isFinal ?? false))
        }
    }
}
