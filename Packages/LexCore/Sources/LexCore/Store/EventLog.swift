import Foundation
import CryptoKit

/// Append-only, hash-chained (§9): `hash = SHA256(prevHash + canonical JSON of the event with
/// seq/prevHash/hash cleared, sorted keys)`. Persisted to `events.jsonl`.
public actor EventLog {
    private let store: FileStore
    private var events: [ReviewEvent]
    /// Undecodable lines skipped at load: the rest of the history is kept, but the chain is broken.
    private let corruptLines: Int

    public init(store: FileStore) {
        self.store = store
        (events, corruptLines) = store.readLinesSkippingCorrupt("events.jsonl", as: ReviewEvent.self)
    }

    public func append(_ e: ReviewEvent) -> ReviewEvent {
        var e = e
        e.seq = events.count + 1
        e.prevHash = events.last?.hash ?? ""
        e.hash = Self.hash(prevHash: e.prevHash, of: e)
        events.append(e)
        do { try store.appendLine("events.jsonl", e) }
        catch { NSLog("[Store] failed to append review event: %@", String(describing: error)) }
        return e
    }

    public func all() -> [ReviewEvent] { events }

    /// Never crashes: a break just makes this false (Me shows one warning line).
    public func verifyChain() -> Bool {
        guard corruptLines == 0 else { return false }
        var expectedPrev = ""
        for e in events {
            guard e.prevHash == expectedPrev, e.hash == Self.hash(prevHash: e.prevHash, of: e) else { return false }
            expectedPrev = e.hash
        }
        return true
    }

    private static func hash(prevHash: String, of e: ReviewEvent) -> String {
        var canonical = e
        canonical.seq = 0
        canonical.prevHash = ""
        canonical.hash = ""
        let json = (try? JSONCoding.encoder.encode(canonical)) ?? Data()
        var input = Data(prevHash.utf8)
        input.append(json)
        let digest = SHA256.hash(data: input)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
