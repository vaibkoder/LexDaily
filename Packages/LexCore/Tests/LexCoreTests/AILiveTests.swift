import Foundation
import Testing
@testable import LexCore

/// Live smoke tests against api.anthropic.com. Skipped unless the user has exported LEX_LIVE_AI=1 and
/// ANTHROPIC_API_KEY. The key is read from the environment only and never printed.
@Suite(.enabled(if: AIFixtures.liveEnabled))
struct LiveAITests {
    private var client: AnthropicClient {
        AnthropicClient(keys: InMemoryKeyStore(ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"]))
    }

    @Test func gradesTheModelAnswerAgainstItsOwnRubric() async throws {
        let q = TestData.seedQuestions()[0]
        let r = try await AnswerGrader.grade(question: q, answer: .trusted(q.modelAnswer), llm: client)
        #expect(!r.hits.isEmpty)
    }

    @Test func pingSucceeds() async throws {
        let gate = AIGate(inner: client, keys: InMemoryKeyStore(ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"]),
                          currentAck: { Acknowledgement(acknowledgedAt: Date(), version: 1) }, clock: SystemClock())
        try await gate.ping()
    }
}
