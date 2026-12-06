import Foundation

/// Synthesises one Concept per seed question (id = question id) on first run, then persists
/// `concepts.json` and `concept_states.json` — later launches reload from disk.
public actor ConceptRepository {
    private let store: FileStore
    private var concepts: [Concept]
    private var stateMap: [String: ConceptState]

    public init(store: FileStore, seeds: [Question]) {
        self.store = store
        if let saved = try? store.read("concepts.json", as: [Concept].self) {
            concepts = saved
        } else {
            concepts = seeds.map(Self.seedConcept)
        }
        stateMap = (try? store.read("concept_states.json", as: [String: ConceptState].self)) ?? [:]
    }

    public func all() -> [Concept] { concepts }

    public func concepts(status: ConceptStatus) -> [Concept] {
        concepts.filter { $0.status == status }
    }

    public func upsert(_ cs: [Concept]) {
        for c in cs {
            if let i = concepts.firstIndex(where: { $0.id == c.id }) { concepts[i] = c } else { concepts.append(c) }
        }
        persistConcepts()
    }

    public func states() -> [String: ConceptState] { stateMap }

    public func setState(_ s: ConceptState) {
        stateMap[s.conceptId] = s
        persistStates()
    }

    private func persistConcepts() {
        do { try store.write("concepts.json", concepts) }
        catch { NSLog("[Store] failed to persist concepts: %@", String(describing: error)) }
    }

    private func persistStates() {
        do { try store.write("concept_states.json", stateMap) }
        catch { NSLog("[Store] failed to persist concept states: %@", String(describing: error)) }
    }

    /// A seed question is its own concept. Stale seeds are paused (invariant 2).
    private static func seedConcept(_ q: Question) -> Concept {
        var sourceIds: [String] = []
        for c in q.citations where !sourceIds.contains(c.source) { sourceIds.append(c.source) }
        return Concept(id: q.id, statement: q.topic, domain: q.domain, topic: q.topic,
                       practiceTags: [q.practiceContext], sourceIds: sourceIds,
                       status: q.currency.status == .stale ? .stale : .active)
    }
}
