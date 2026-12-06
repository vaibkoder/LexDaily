import Foundation

/// Sends each request to the client for the provider selected in settings (ADR-0003). Sits inside
/// `AIGate`, so the gate's key and acknowledgement checks have already run for that same provider.
public struct ProviderRouter: LLMClient {
    private let clients: [AIProvider: any LLMClient]
    private let currentProvider: @Sendable () async -> AIProvider

    public init(clients: [AIProvider: any LLMClient],
                currentProvider: @escaping @Sendable () async -> AIProvider) {
        self.clients = clients
        self.currentProvider = currentProvider
    }

    public func run(_ req: LLMRequest) async throws -> JSONValue {
        guard let client = clients[await currentProvider()] else { throw AIError.noKey }
        return try await client.run(req)
    }
}
