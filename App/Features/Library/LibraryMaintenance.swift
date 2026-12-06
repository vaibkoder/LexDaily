import Foundation
import LexCore

/// Keeps concepts and questions in step with the library (invariants 1–2). Called at launch
/// (`AppServices.bootstrap`), whenever a source changes in E1, and before a session is planned.
enum LibraryMaintenance {
    /// Runs `Staleness.apply` over the whole library and saves the concepts it pauses (`.stale`), so a
    /// superseded or out-of-horizon source stops being served straight away, not only after the next
    /// session's prefetch. Returns how many concepts changed.
    @discardableResult
    static func applyStaleness(_ repos: Repositories, now: Date) async -> Int {
        let changed = Staleness.apply(sources: await repos.sources.sources(),
                                      concepts: await repos.concepts.all(), now: now)
        guard !changed.isEmpty else { return 0 }
        await repos.concepts.upsert(changed)
        NSLog("%@", "[Library] staleness paused \(changed.count) concept(s)")
        return changed.count
    }

    /// Before a source is deleted: retires every concept built from it and every question citing it,
    /// so nothing grounded in a deleted source can be served (invariant 1).
    static func retireDependents(ofSource sourceId: String, _ repos: Repositories) async {
        let concepts = await repos.concepts.all()
            .filter { $0.sourceIds.contains(sourceId) && $0.status != .retired }
            .map { c -> Concept in
                var retired = c
                retired.status = .retired
                return retired
            }
        if !concepts.isEmpty { await repos.concepts.upsert(concepts) }

        let questions = await repos.questions.all()
            .filter { q in q.retiredReason == nil && q.citations.contains { $0.source == sourceId } }
        for q in questions { await repos.questions.retire(q.id, reason: "source deleted") }
        NSLog("%@", "[Library] source deleted: retired \(concepts.count) concept(s), \(questions.count) question(s)")
    }
}
