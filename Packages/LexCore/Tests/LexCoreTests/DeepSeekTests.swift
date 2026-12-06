import Foundation
import Testing
@testable import LexCore

/// ADR-0003: the opt-in DeepSeek provider, its gate and its acknowledgement.
@Suite struct DeepSeekTests {
    private func decode(_ data: Data?) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: try #require(data))
    }

    @Test func requestIsJSONModeWithTheSchemaInTheSystemPrompt() throws {
        let r = try DeepSeekClient.urlRequest(for: AIFixtures.request(context: ["P1"]), key: AIFixtures.fakeKey)
        #expect(r.url?.absoluteString == "https://api.deepseek.com/chat/completions")
        #expect(r.value(forHTTPHeaderField: "Authorization") == "Bearer \(AIFixtures.fakeKey)")
        #expect(r.value(forHTTPHeaderField: "x-api-key") == nil)
        guard case let .object(body) = try decode(r.httpBody),
              case let .array(messages)? = body["messages"],
              case let .object(system)? = messages.first, case let .string(prompt)? = system["content"]
        else { Issue.record("unexpected body shape"); return }
        #expect(body["model"] == .string("deepseek-flash"))
        #expect(body["response_format"] == .object(["type": .string("json_object")]))
        #expect(body["thinking"] == .object(["type": .string("disabled")]))
        #expect(prompt.hasPrefix("SYS\n\nP1"))
        #expect(prompt.contains("JSON Schema"))
        #expect(prompt.contains(#""required":["x"]"#))
        #expect(messages.last == .object(["role": .string("user"), "content": .string("U")]))
        #expect(!String(decoding: r.httpBody!, as: UTF8.self).contains(AIFixtures.fakeKey))
    }

    @Test func retriesOnceOnEmptyContentThenParses() async throws {
        let stub = AITransportStub([.success((200, AITransportStub.completion(""))),
                                    .success((200, AITransportStub.completion(#"{"x":"ok"}"#)))])
        let out = try await stub.deepSeekClient(key: AIFixtures.fakeKey).run(AIFixtures.request())
        #expect(out == .object(["x": .string("ok")]))
        #expect(stub.requests.count == 2)
    }

    @Test func errorsAreMappedAndScrubbed() async {
        let key = AIFixtures.fakeKey
        #expect(DeepSeekClient.error(status: 429, body: Data(), key: key) == .rateLimited)
        let body = Data(#"{"error":{"message":"bad key \#(key)"}}"#.utf8)
        #expect(DeepSeekClient.error(status: 401, body: body, key: key) == .server("HTTP 401 bad key [key]"))
        #expect(DeepSeekClient.error(status: 402, body: Data(), key: key) == .server("HTTP 402 insufficient balance"))
        let cutOff = AITransportStub([.success((200, AITransportStub.completion(#"{"x":"#, finish: "length")))])
        await #expect(throws: AIError.badOutput("not JSON (finish_reason length)")) {
            try await cutOff.deepSeekClient(key: key).run(AIFixtures.request())
        }
        await #expect(throws: AIError.noKey) {
            try await AITransportStub([]).deepSeekClient(key: nil).run(AIFixtures.request())
        }
    }

    @Test func gateNeedsTheSelectedProvidersKeyAndAcknowledgement() async throws {
        let now = AIFixtures.now
        let keys = InMemoryKeyStore(nil)
        try keys.setAPIKey(AIFixtures.fakeKey, for: .anthropic)
        let anthropicAck = Acknowledgement(acknowledgedAt: now, version: 1, provider: .anthropic)
        func gate(_ p: AIProvider, ack: Acknowledgement?) -> AIGate {
            AIGate(inner: FakeLLM(), keys: keys, currentAck: { ack }, currentProvider: { p }, clock: FixedClock(now))
        }
        try await gate(.anthropic, ack: anthropicAck).ping()
        await #expect(throws: AIError.noKey) { try await gate(.deepseek, ack: anthropicAck).ping() }
        try keys.setAPIKey(AIFixtures.fakeKey, for: .deepseek)
        await #expect(throws: AIError.acknowledgementLapsed) { try await gate(.deepseek, ack: anthropicAck).ping() }
        try await gate(.deepseek, ack: Acknowledgement(acknowledgedAt: now, version: 1, provider: .deepseek)).ping()
    }

    @Test func switchingProviderNeedsAFreshAcknowledgement() async {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lexcore-deepseek-\(UUID().uuidString)")
        let repo = SettingsRepository(store: FileStore(root: root))
        await repo.acknowledge(at: AIFixtures.now)
        #expect(await repo.currentAck()?.effectiveProvider == .anthropic)
        await repo.update { $0.aiProvider = .deepseek }
        #expect(await repo.currentAck() == nil)
        await repo.acknowledge(at: AIFixtures.now)
        #expect(await repo.currentAck()?.provider == .deepseek)
        await repo.update { $0.aiProvider = nil }
        #expect(await repo.currentAck()?.effectiveProvider == .anthropic)   // the old Anthropic ack still stands
    }

    @Test func legacyRecordsDecodeAsAnthropic() throws {
        let ack = try JSONCoding.decoder.decode(Acknowledgement.self,
                                                from: Data(#"{"acknowledged_at":"2026-09-01T00:00:00Z","version":1}"#.utf8))
        #expect(ack.effectiveProvider == .anthropic)
        #expect(AppSettings().provider == .anthropic)
    }

    @Test func routerSendsToTheSelectedProvider() async throws {
        let router = ProviderRouter(clients: [.anthropic: AIScriptedLLM { _ in .string("a") },
                                              .deepseek: AIScriptedLLM { _ in .string("d") }],
                                    currentProvider: { .deepseek })
        #expect(try await router.run(AIFixtures.request()) == .string("d"))
    }
}
