import Foundation

/// Persists `vetting.json`: one record per question id. Writes throw and leave memory unchanged on
/// failure, so the UI never shows a verdict as saved when it isn't.
public actor VetRepository {
    private let store: FileStore
    private var records: [String: VetRecord]

    public init(store: FileStore) {
        self.store = store
        let list = (try? store.read("vetting.json", as: [VetRecord].self)) ?? []
        records = Dictionary(list.map { ($0.questionId, $0) }, uniquingKeysWith: { _, new in new })
    }

    public func all() -> [VetRecord] {
        records.values.sorted { $0.updatedAt < $1.updatedAt }
    }

    public func record(for questionId: String) -> VetRecord? { records[questionId] }

    /// Adds or replaces the record for `r.questionId`.
    public func save(_ r: VetRecord) throws {
        var next = records
        next[r.questionId] = r
        try commit(next)
    }

    /// Back to "not vetted".
    public func clear(_ questionId: String) throws {
        var next = records
        next[questionId] = nil
        try commit(next)
    }

    private func commit(_ next: [String: VetRecord]) throws {
        try store.write("vetting.json", next.values.sorted { $0.questionId < $1.questionId })
        records = next
    }
}
