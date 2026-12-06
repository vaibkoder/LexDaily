import Foundation

/// Concepts → verified questions. Nothing here throws: an AI failure means fewer proposals or questions,
/// never an unverified one (every question comes from `Generator.generateVerified`: wall + verifier).
public enum Pipeline {
    static let batchSize = 12
    static let prefetchLimit = 5
    static let prefetchWindow: TimeInterval = 2 * 86_400
    static let maxConcurrentConcepts = 3

    /// Batches of ≤ 12 passages (sent as cached context) → `ConceptExtractor`; deduped across batches by the
    /// normalised statement. All results are `.proposed`: nothing is scheduled until kept in triage.
    public static func extractConcepts(source: Source, passages: [Passage], llm: any LLMClient) async -> [ConceptProposal] {
        var seen = Set<String>()
        var out: [ConceptProposal] = []
        for start in stride(from: 0, to: passages.count, by: batchSize) {
            let batch = Array(passages[start..<min(start + batchSize, passages.count)])
            do {
                for var proposal in try await ConceptExtractor.extract(source: source, passages: batch, llm: llm) {
                    let key = GroundingWall.normalise(proposal.concept.statement)
                    guard !key.isEmpty, seen.insert(key).inserted else { continue }
                    proposal.concept.status = .proposed
                    out.append(proposal)
                }
            } catch AIError.badOutput(let why) {
                NSLog("%@", "[Pipeline] extraction batch at \(start) for \(source.id) dropped: \(why)")
            } catch {
                // No key, lapsed acknowledgement, offline…: later batches would fail the same way.
                NSLog("%@", "[Pipeline] extraction for \(source.id) stopped at batch \(start): \(error)")
                break
            }
        }
        return out
    }

    /// Per concept: one operative format (`rule`/`framework`), one `issue-spot`, plus a `clause-clinic` when
    /// the source is a precedent. Stale/retired concepts, seed concepts (no passages) and concepts citing a
    /// superseded or past-horizon source are skipped.
    public static func generate(for concepts: [Concept], sources: SourceRepository, llm: any LLMClient,
                                now: Date) async -> [Question] {
        let byId = Dictionary((await sources.sources()).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var jobs: [PipelineJob] = []
        for concept in concepts where concept.status != .stale && concept.status != .retired {
            if let job = await job(for: concept, byId: byId, sources: sources, now: now) { jobs.append(job) }
        }
        return await run(jobs, llm: llm, now: now)
    }

    /// Staleness first, then up to 5 due, sourced concepts that are short of unused questions.
    public static func prefetch(repos: Repositories, llm: any LLMClient, now: Date) async {
        let changed = Staleness.apply(sources: await repos.sources.sources(),
                                      concepts: await repos.concepts.all(), now: now)
        if !changed.isEmpty { await repos.concepts.upsert(changed) }

        let targets = prefetchTargets(concepts: await repos.concepts.all(), states: await repos.concepts.states(),
                                      questions: await repos.questions.active(), events: await repos.events.all(),
                                      now: now)
        guard !targets.isEmpty else { return }
        let questions = await generate(for: targets, sources: repos.sources, llm: llm, now: now)
        if !questions.isEmpty { await repos.questions.add(questions) }
        NSLog("%@", "[Pipeline] prefetch: \(targets.count) concepts → \(questions.count) questions")
    }

    /// Active concepts with passages (so never seeds), due within 2 days (no state yet = due now), with
    /// fewer than 2 unused questions (unused = no `ReviewEvent` for the question id). Most due first.
    static func prefetchTargets(concepts: [Concept], states: [String: ConceptState], questions: [Question],
                                events: [ReviewEvent], now: Date) -> [Concept] {
        let used = Set(events.map(\.questionId))
        var unused: [String: Int] = [:]
        for q in questions where !used.contains(q.id) {
            for id in q.conceptIds ?? [q.id] { unused[id, default: 0] += 1 }
        }
        let horizon = now.addingTimeInterval(prefetchWindow)
        return concepts
            .filter { $0.status == .active && !$0.passageIds.isEmpty && unused[$0.id, default: 0] < 2 }
            .map { (concept: $0, due: states[$0.id]?.due ?? now) }
            .filter { $0.due <= horizon }
            .sorted { ($0.due, $0.concept.id) < ($1.due, $1.concept.id) }
            .prefix(prefetchLimit)
            .map(\.concept)
    }

    /// `framework` when the concept reads as a multi-step test, otherwise `rule`.
    static func formats(for concept: Concept, source: Source) -> [QuestionFormat] {
        let words = Set((concept.statement + " " + concept.topic).lowercased()
            .split { !$0.isLetter }.map(String.init))
        var formats: [QuestionFormat] = [words.isDisjoint(with: frameworkCues) ? .rule : .framework, .issueSpot]
        if source.type == .precedent { formats.append(.clauseClinic) }
        return formats
    }

    private static let frameworkCues: Set<String> = [
        "steps", "step", "test", "factors", "framework", "stages", "procedure", "process", "limbs", "elements",
    ]

    private static func job(for concept: Concept, byId: [String: Source], sources: SourceRepository,
                            now: Date) async -> PipelineJob? {
        let cited = concept.sourceIds.compactMap { byId[$0] }
        if cited.contains(where: { Staleness.isStale($0, now: now) }) {
            NSLog("%@", "[Pipeline] skipped \(concept.id): a source is superseded or past its horizon")
            return nil
        }
        for source in cited where !source.isSeed {
            let passages = await sources.passages(sourceId: source.id)
            guard !passages.isEmpty else { continue }
            return PipelineJob(concept: concept, source: source, passages: passages,
                               formats: formats(for: concept, source: source))
        }
        return nil
    }

    /// At most 3 concepts in flight; results keep the input order.
    private static func run(_ jobs: [PipelineJob], llm: any LLMClient, now: Date) async -> [Question] {
        var results = [[Question]](repeating: [], count: jobs.count)
        await withTaskGroup(of: (Int, [Question]).self) { group in
            var next = 0
            func submit() {
                let i = next, job = jobs[i]
                next += 1
                group.addTask {
                    (i, await Generator.generateVerified(concept: job.concept, source: job.source,
                                                         passages: job.passages, formats: job.formats,
                                                         llm: llm, now: now))
                }
            }
            while next < min(maxConcurrentConcepts, jobs.count) { submit() }
            for await (i, questions) in group {
                results[i] = questions
                if next < jobs.count { submit() }
            }
        }
        return results.flatMap { $0 }
    }
}

private struct PipelineJob: Sendable {
    let concept: Concept
    let source: Source
    let passages: [Passage]
    let formats: [QuestionFormat]
}
