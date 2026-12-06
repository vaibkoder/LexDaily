import Foundation
import Testing
@testable import LexCore

/// L2a fixtures: user sources with real passages, on top of the seed repositories.
private enum PipelineFixtures {
    static let now = TestData.clock.now

    static func source(_ id: String, _ type: SourceType, monthsOld: Int, supersededBy: String? = nil,
                       isSeed: Bool = false) -> Source {
        let asAt = Calendar(identifier: .gregorian).date(byAdding: .month, value: -monthsOld, to: now)!
        return Source(id: id, title: "\(id) title", shortName: id, type: type, asAt: asAt,
                      domains: ["Data protection"], addedAt: asAt, supersededBy: supersededBy, isSeed: isSeed)
    }

    /// Distinct passages, each long enough for FakeLLM's 8-word anchors.
    static func passages(_ sourceId: String, count: Int) -> [Passage] {
        (1...count).map { n in
            Passage(id: "\(sourceId)#s-\(n)", sourceId: sourceId, locator: "s \(n)",
                    text: "Section \(n) provides that an organisation must notify the affected individual "
                        + "within \(n + 2) days of assessing a notifiable breach under this Act.")
        }
    }

    static func concept(_ id: String, sourceId: String, status: ConceptStatus = .active,
                        statement: String = "A notifiable breach must be reported promptly.") -> Concept {
        Concept(id: id, statement: statement, domain: "Data protection", topic: "Breach notification",
                passageIds: ["\(sourceId)#s-1"], sourceIds: [sourceId], status: status)
    }

    static func question(_ id: String, conceptId: String) -> Question {
        var q = TestData.seedQuestions()[0]
        q.id = id
        q.conceptIds = [conceptId]
        q.currency = Currency(status: .current, note: "")
        return q
    }

    static func event(questionId: String) -> ReviewEvent {
        ReviewEvent(id: UUID(), questionId: questionId, sessionId: UUID(), shownAt: now, answeredAt: now,
                    activeSeconds: 30, grader: .selfGraded, rubricHits: [], conceptRatings: [:],
                    overridden: false, disputed: false)
    }
}

/// Wraps FakeLLM and records each request's cached-context size.
private final class PipelineRecordingLLM: LLMClient, @unchecked Sendable {
    private let lock = NSLock()
    private var sizes: [String: [Int]] = [:]
    let failWith: AIError?

    init(failWith: AIError? = nil) { self.failWith = failWith }

    func run(_ req: LLMRequest) async throws -> JSONValue {
        lock.withLock { sizes[req.promptVersion, default: []].append(req.cachedContext.count) }
        if let failWith { throw failWith }
        return try await FakeLLM().run(req)
    }

    func contextSizes(_ version: String) -> [Int] { lock.withLock { sizes[version] ?? [] } }
}

@Suite struct PipelineTests {
    private typealias F = PipelineFixtures

    // MARK: Extraction

    @Test func pipelineExtractionBatchesByTwelveDropsTheBadItemAndDedupes() async {
        let s = F.source("acme-act", .statute, monthsOld: 2)
        var ps = F.passages("acme-act", count: 25)
        // Batch 2 starts with a restatement of s 1 (same locator and words): it must dedupe away.
        ps[12] = Passage(id: "acme-act#s-1-bis", sourceId: "acme-act", locator: "s 1", text: ps[0].text)
        let llm = PipelineRecordingLLM()
        let out = await Pipeline.extractConcepts(source: s, passages: ps, llm: llm)

        #expect(llm.contextSizes(AIPrompt.Extract.version) == [12, 12, 1])
        // FakeLLM proposes 2–3 real, anchored concepts per batch plus 1 deliberately bad one (dropped by
        // ConceptExtractor's post-check); batch 2's restatement of s 1 has the same text/locator as batch
        // 1's, so it produces the same statement and is deduped away by Pipeline's cross-batch `seen`.
        #expect(!out.map(\.anchorPassageId).contains("acme-act#s-1-bis"))
        #expect(out.contains { $0.anchorPassageId == "acme-act#s-1" })
        #expect(out.contains { $0.anchorPassageId == "acme-act#s-25" })
        #expect(out.allSatisfy { $0.concept.status == .proposed && $0.concept.sourceIds == ["acme-act"] })
        #expect(Set(out.map { GroundingWall.normalise($0.concept.statement) }).count == out.count)
    }

    @Test func pipelineExtractionStopsQuietlyWhenTheGateRefuses() async {
        let llm = PipelineRecordingLLM(failWith: .noKey)
        let out = await Pipeline.extractConcepts(source: F.source("acme-act", .statute, monthsOld: 2),
                                                 passages: F.passages("acme-act", count: 30), llm: llm)
        #expect(out.isEmpty)
        #expect(llm.contextSizes(AIPrompt.Extract.version).count == 1)
    }

    // MARK: Generation

    @Test func pipelineGenerateReturnsOnlyPassingQuestionsPerFormatPlan() async {
        let repos = TestData.repositories()
        let statute = F.source("acme-act", .statute, monthsOld: 2)
        let precedent = F.source("acme-spa", .precedent, monthsOld: 2)
        let old = F.source("old-act", .statute, monthsOld: 13)
        for s in [statute, precedent, old] { await repos.sources.add(s, passages: F.passages(s.id, count: 3)) }
        let seedConcept = await repos.concepts.all()[0]

        let concepts = [
            F.concept("acme-act-c-1", sourceId: "acme-act"),
            F.concept("acme-spa-c-1", sourceId: "acme-spa",
                      statement: "The three-step test for a valid limitation clause."),
            F.concept("old-act-c-1", sourceId: "old-act"),                       // past horizon: skipped
            F.concept("acme-act-c-2", sourceId: "acme-act", status: .stale),     // stale: skipped
            seedConcept,                                                          // no passages: skipped
        ]
        let qs = await Pipeline.generate(for: concepts, sources: repos.sources, llm: FakeLLM(), now: F.now)

        #expect(qs.map(\.format) == [.rule, .issueSpot, .framework, .issueSpot, .clauseClinic])
        #expect(qs.compactMap(\.conceptIds).flatMap { $0 } == ["acme-act-c-1", "acme-act-c-1",
                                                               "acme-spa-c-1", "acme-spa-c-1", "acme-spa-c-1"])
        let sources = Dictionary(uniqueKeysWithValues: (await repos.sources.sources()).map { ($0.id, $0) })
        for q in qs {
            #expect(q.origin == .generated(model: ModelConfig.model(for: .main), promptVersion: AIPrompt.Generate.version))
            #expect(q.currency.status == .current)
            let passages = await repos.sources.passages(sourceId: q.citations[0].source)
            #expect(GroundingWall.check(q, sources: sources, passages: passages).isEmpty)
            #expect(!q.citations.contains { $0.anchor == FakeLLM.invented })
        }
    }

    // MARK: Prefetch

    @Test func pipelinePrefetchCapsAtFiveAndSkipsSeeds() async {
        let repos = TestData.repositories()
        await repos.sources.add(F.source("acme-act", .statute, monthsOld: 2), passages: F.passages("acme-act", count: 2))
        let ids = (1...7).map { "acme-act-c-\($0)" }
        await repos.concepts.upsert(ids.map { F.concept($0, sourceId: "acme-act") })
        let seedIds = Set(TestData.seedQuestions().map(\.id))

        await Pipeline.prefetch(repos: repos, llm: FakeLLM(), now: F.now)

        let generated = await repos.questions.all().filter { !seedIds.contains($0.id) }
        let covered = Set(generated.flatMap { $0.conceptIds ?? [] })
        #expect(covered == Set(ids.prefix(5)))       // all due now → id order, capped at 5
        #expect(covered.isDisjoint(with: seedIds))
        #expect(generated.count == 10)               // rule + issue-spot each
    }

    @Test func pipelinePrefetchSkipsCoveredFutureAndStaleConcepts() async {
        let repos = TestData.repositories()
        await repos.sources.add(F.source("acme-act", .statute, monthsOld: 2), passages: F.passages("acme-act", count: 2))
        await repos.sources.add(F.source("old-act", .statute, monthsOld: 13), passages: F.passages("old-act", count: 2))
        await repos.concepts.upsert([
            F.concept("used", sourceId: "acme-act"),      // 2 questions, both answered → 0 unused → picked
            F.concept("covered", sourceId: "acme-act"),   // 2 unused questions → skipped
            F.concept("later", sourceId: "acme-act"),     // due in 10 days → skipped
            F.concept("aging", sourceId: "old-act"),      // 13-month statute → stale, skipped
        ])
        await repos.questions.add([F.question("used-q1", conceptId: "used"), F.question("used-q2", conceptId: "used"),
                                   F.question("covered-q1", conceptId: "covered"),
                                   F.question("covered-q2", conceptId: "covered")])
        _ = await repos.events.append(F.event(questionId: "used-q1"))
        _ = await repos.events.append(F.event(questionId: "used-q2"))
        await repos.concepts.setState(ConceptState(conceptId: "later", stability: 10, difficulty: 5,
                                                   due: F.now.addingTimeInterval(10 * 86_400), reps: 3, lapses: 0,
                                                   lastReview: F.now, phase: .review))

        await Pipeline.prefetch(repos: repos, llm: FakeLLM(), now: F.now)

        let fresh = await repos.questions.all().filter { $0.origin != nil && $0.origin != .seed }
        #expect(Set(fresh.flatMap { $0.conceptIds ?? [] }) == ["used"])
        #expect(await repos.concepts.all().first { $0.id == "aging" }?.status == .stale)
        #expect(await repos.concepts.all().first { $0.id == "covered" }?.status == .active)
    }

    // MARK: Staleness

    @Test func pipelineStalenessPausesAgedAndSupersededSourcesOnly() {
        let sources = [
            F.source("aged-act", .statute, monthsOld: 13),
            F.source("recent-act", .statute, monthsOld: 11),
            F.source("replaced-act", .statute, monthsOld: 1, supersededBy: "replaced-act-2027"),
            F.source("seed-text", .textbook, monthsOld: 120, isSeed: true),
            F.source("my-notes", .ownNotes, monthsOld: 120),
            F.source("old-guide", .guidance, monthsOld: 23),
        ]
        let concepts = sources.map { F.concept("\($0.id)-c", sourceId: $0.id) }
            + [F.concept("retired-c", sourceId: "aged-act", status: .retired)]

        let changed = Staleness.apply(sources: sources, concepts: concepts, now: F.now)

        #expect(changed.map(\.id) == ["aged-act-c", "replaced-act-c"])
        #expect(changed.allSatisfy { $0.status == .stale })
        #expect(Staleness.isStale(sources[3], now: F.now) == false)   // the seed textbook is untouched
        #expect(Staleness.apply(sources: sources, concepts: changed, now: F.now).isEmpty)   // idempotent
    }
}
