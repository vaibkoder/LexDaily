import Foundation
import Testing
@testable import LexCore

@Suite struct AIGateTests {
    private func gate(key: String? = AIFixtures.fakeKey, ackDaysAgo: Double?, inner: any LLMClient = FakeLLM()) -> AIGate {
        let now = AIFixtures.now
        let ack = ackDaysAgo.map { Acknowledgement(acknowledgedAt: now.addingTimeInterval(-$0 * 86_400), version: 1) }
        return AIGate(inner: inner, keys: InMemoryKeyStore(key), currentAck: { ack }, clock: FixedClock(now))
    }

    @Test func refusesWithoutAKey() async {
        for key in [nil, "", "  "] as [String?] {
            await #expect(throws: AIError.noKey) { try await gate(key: key, ackDaysAgo: 1).ping() }
        }
    }

    @Test func refusesOnDay31AndWithoutAnAcknowledgement() async throws {
        try await gate(ackDaysAgo: 0).ping()
        try await gate(ackDaysAgo: 30).ping()
        await #expect(throws: AIError.acknowledgementLapsed) { try await gate(ackDaysAgo: 31).ping() }
        await #expect(throws: AIError.acknowledgementLapsed) { try await gate(ackDaysAgo: nil).ping() }
    }

    @Test func pingIsAOneTokenRequestAndToleratesACutOffReply() async throws {
        #expect(AIGate.pingRequest.maxTokens == 1)
        let cutOff = AIScriptedLLM { _ in throw AIError.badOutput("not JSON (stop_reason max_tokens)") }
        try await gate(ackDaysAgo: 1, inner: cutOff).ping()
        let rejected = AIScriptedLLM { _ in throw AIError.server("HTTP 401 authentication_error") }
        await #expect(throws: AIError.server("HTTP 401 authentication_error")) {
            try await gate(ackDaysAgo: 1, inner: rejected).ping()
        }
    }
}
