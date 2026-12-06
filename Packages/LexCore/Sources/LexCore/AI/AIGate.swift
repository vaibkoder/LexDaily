import Foundation

/// Refuses with `.noKey` or `.acknowledgementLapsed` (> 30 days). Features only ever see this.
public struct AIGate: LLMClient {
    static let ackValidity: TimeInterval = 30 * 86_400

    private let inner: any LLMClient
    private let keys: any KeyStore
    private let currentAck: @Sendable () async -> Acknowledgement?
    private let currentProvider: @Sendable () async -> AIProvider
    private let clock: any LexClock

    public init(inner: any LLMClient, keys: any KeyStore,
                currentAck: @escaping @Sendable () async -> Acknowledgement?,
                currentProvider: @escaping @Sendable () async -> AIProvider = { .anthropic },
                clock: any LexClock) {
        self.inner = inner
        self.keys = keys
        self.currentAck = currentAck
        self.currentProvider = currentProvider
        self.clock = clock
    }

    public func run(_ req: LLMRequest) async throws -> JSONValue {
        let provider = await currentProvider()
        let key = keys.apiKey(for: provider)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !key.isEmpty else { throw AIError.noKey }
        // ADR-0003: an acknowledgement only covers the provider it was given for.
        guard let ack = await currentAck(), ack.effectiveProvider == provider,
              clock.now.timeIntervalSince(ack.acknowledgedAt) <= Self.ackValidity
        else { throw AIError.acknowledgementLapsed }
        return try await inner.run(req)
    }

    /// S1's "Test key": a minimal (1-token) request through the gate. The reply is cut off at one token, so
    /// an unparseable body still means the key was accepted; auth, network and server errors propagate.
    public func ping() async throws {
        do {
            _ = try await run(Self.pingRequest)
        } catch AIError.badOutput {
            return
        }
    }

    static let pingVersion = "ping-1"

    static let pingRequest = LLMRequest(
        system: "Health check. Reply with {\"ok\": true}.", user: .trusted("ping"),
        output: OutputSchema(name: "ping", schema: AIPrompt.object(["ok": AIPrompt.boolean])),
        maxTokens: 1, promptVersion: pingVersion)
}
