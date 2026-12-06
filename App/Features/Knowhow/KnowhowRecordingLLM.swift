import Foundation
import LexCore

/// Wraps `services.ai` (the `AIGate`) so C3 can tell *why* `Generator.generateVerified` came back
/// empty: it swallows errors, but a gate refusal (`.noKey`, `.acknowledgementLapsed`) or `.offline`
/// must be said honestly instead of "0 passed the checks". Every call still goes through the gate.
struct KnowhowRecordingLLM: LLMClient {
    let inner: any LLMClient
    let recorder = KnowhowAIErrorRecorder()

    func run(_ req: LLMRequest) async throws -> JSONValue {
        do {
            return try await inner.run(req)
        } catch let error as AIError {
            await recorder.record(error)
            throw error
        }
    }
}

/// The first `AIError` seen during one generation run.
actor KnowhowAIErrorRecorder {
    private(set) var first: AIError?

    func record(_ error: AIError) {
        if first == nil { first = error }
    }
}
