import Foundation

/// Persists `nuggets.json`. Writes throw, and a failed write leaves memory as it was, so the UI can
/// keep the user's text and never show "Saved" for a note that isn't on disk.
public actor NuggetRepository {
    private let store: FileStore
    private var nuggets: [Nugget]
    private var failWrites = false

    public init(store: FileStore) {
        self.store = store
        nuggets = (try? store.read("nuggets.json", as: [Nugget].self)) ?? []
    }

    public func all() -> [Nugget] { nuggets }

    public func add(_ n: Nugget) throws {
        try commit(nuggets + [n])
    }

    public func update(_ n: Nugget) throws {
        guard let i = nuggets.firstIndex(where: { $0.id == n.id }) else { return }
        var next = nuggets
        next[i] = n
        try commit(next)
    }

    public func delete(_ id: String) throws {
        try commit(nuggets.filter { $0.id != id })
    }

    /// DEBUG seam (`-failNuggetSave`): every write fails, to exercise the recoverable-failure path.
    public func setFailWritesForTesting(_ on: Bool) { failWrites = on }

    public struct WriteFailed: Error {}

    private func commit(_ next: [Nugget]) throws {
        if failWrites { throw WriteFailed() }
        try store.write("nuggets.json", next)
        nuggets = next
    }
}
