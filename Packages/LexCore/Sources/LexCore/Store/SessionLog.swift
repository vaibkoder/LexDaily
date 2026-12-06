import Foundation

/// `sessions.jsonl` is append-only; the last record per id wins (§9).
public actor SessionLog {
    private let store: FileStore
    private var records: [UUID: SessionRecord] = [:]
    private var order: [UUID] = []   // first-seen order, for stable output

    public init(store: FileStore) {
        self.store = store
        for r in store.readLinesSkippingCorrupt("sessions.jsonl", as: SessionRecord.self).values {
            if records[r.id] == nil { order.append(r.id) }
            records[r.id] = r
        }
    }

    public func start(mode: SessionMode, at: Date) -> SessionRecord {
        let r = SessionRecord(id: UUID(), mode: mode, startedAt: at, activeMinutes: 0, questionIds: [], completed: false)
        records[r.id] = r
        order.append(r.id)
        persist(r)
        return r
    }

    public func finish(_ id: UUID, completed: Bool, at: Date, questionIds: [String]) {
        guard var r = records[id] else { return }
        r.endedAt = at
        r.completed = completed
        r.questionIds = questionIds
        r.activeMinutes = max(0, at.timeIntervalSince(r.startedAt) / 60)
        records[id] = r
        persist(r)
    }

    public func all() -> [SessionRecord] { order.compactMap { records[$0] } }

    private func persist(_ r: SessionRecord) {
        do { try store.appendLine("sessions.jsonl", r) }
        catch { NSLog("[Store] failed to append session record: %@", String(describing: error)) }
    }
}
