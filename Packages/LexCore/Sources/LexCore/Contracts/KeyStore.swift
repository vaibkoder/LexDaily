import Foundation

/// Implementations are nonisolated (sync API). Keys are never logged. One key per provider (ADR-0003).
public protocol KeyStore: Sendable {
    func apiKey(for provider: AIProvider) -> String?
    func setAPIKey(_ k: String?, for provider: AIProvider) throws
}

extension KeyStore {
    /// The Anthropic key: the pre-ADR-0003 single-key API.
    public func apiKey() -> String? { apiKey(for: .anthropic) }
    public func setAPIKey(_ k: String?) throws { try setAPIKey(k, for: .anthropic) }
}

/// NSLock-backed; demo mode and tests. `init(_:)` gives every provider the same key.
public final class InMemoryKeyStore: KeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var keys: [AIProvider: String] = [:]

    public init(_ key: String?) {
        if let key { for p in AIProvider.allCases { keys[p] = key } }
    }

    public func apiKey(for provider: AIProvider) -> String? {
        lock.lock(); defer { lock.unlock() }
        return keys[provider]
    }

    public func setAPIKey(_ k: String?, for provider: AIProvider) throws {
        lock.lock(); defer { lock.unlock() }
        keys[provider] = k
    }
}
