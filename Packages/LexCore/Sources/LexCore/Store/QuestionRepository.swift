import Foundation

/// Persists `questions.generated.json` and `question_overrides.json` (retired reasons + disabled ids).
public actor QuestionRepository {
    private let store: FileStore
    private var seeds: [Question]
    private var generated: [Question]
    private var retired: [String: String]
    private var disabled: Set<String>

    private struct Overrides: Codable {
        var retired: [String: String] = [:]
        var disabled: [String] = []
    }

    public init(store: FileStore, seeds: [Question]) {
        self.store = store
        self.seeds = seeds
        self.generated = (try? store.read("questions.generated.json", as: [Question].self)) ?? []
        let overrides = (try? store.read("question_overrides.json", as: Overrides.self)) ?? Overrides()
        self.retired = overrides.retired
        self.disabled = Set(overrides.disabled)
    }

    public func all() -> [Question] {
        (seeds + generated).map { q in
            var q = q
            if let reason = retired[q.id] { q.retiredReason = reason }
            return q
        }
    }

    /// Not retired, not disabled, not stale (invariant 2).
    public func active() -> [Question] {
        all().filter { $0.retiredReason == nil && !disabled.contains($0.id) && $0.currency.status != .stale }
    }

    public func byId(_ id: String) -> Question? {
        all().first { $0.id == id }
    }

    public func add(_ qs: [Question]) {
        let ids = Set(qs.map(\.id))
        generated.removeAll { ids.contains($0.id) }
        generated.append(contentsOf: qs)
        persistGenerated()
    }

    public func retire(_ id: String, reason: String) {
        retired[id] = reason
        persistOverrides()
    }

    public func setEnabled(_ id: String, _ on: Bool) {
        if on { disabled.remove(id) } else { disabled.insert(id) }
        persistOverrides()
    }

    private func persistGenerated() {
        do { try store.write("questions.generated.json", generated) }
        catch { NSLog("[Store] failed to persist generated questions: %@", String(describing: error)) }
    }

    private func persistOverrides() {
        let overrides = Overrides(retired: retired, disabled: Array(disabled))
        do { try store.write("question_overrides.json", overrides) }
        catch { NSLog("[Store] failed to persist question overrides: %@", String(describing: error)) }
    }
}
