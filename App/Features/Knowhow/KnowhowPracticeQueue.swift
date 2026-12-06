import Foundation
import Observation
import LexCore

/// What one "make practice questions" run came back with.
struct KnowhowPracticeResult {
    var questions: [Question]
    /// Why generation came back empty when it wasn't the grounding checks (no key, lapsed ack, offline…).
    var error: AIError?
    /// The note had questions, and the user removed every one of them from practice.
    var allRemoved = false
}

/// The honest per-note practice status shown on C1 rows (never claims questions that don't exist).
enum KnowhowPracticeStatus: Equatable {
    case preparing, ready(Int), needsAI, unreachable, nonePassed, removed, notYet

    var text: String {
        switch self {
        case .preparing: "Preparing practice\u{2026}"
        case .ready(let n): "\(n) practice Q\(n == 1 ? "" : "s")"
        case .needsAI: "No practice questions yet \u{2014} needs AI access"
        case .unreachable: "No practice questions yet \u{2014} couldn\u{2019}t reach AI"
        case .nonePassed: "No practice questions \u{2014} none passed the checks"
        case .removed: "Removed from practice"
        case .notYet: "No practice questions yet"
        }
    }

    var icon: String {
        switch self {
        case .preparing: "hourglass"
        case .ready: "checkmark.circle"
        case .needsAI: "key"
        case .unreachable: "wifi.slash"
        case .nonePassed: "exclamationmark.circle"
        case .removed: "minus.circle"
        case .notYet: "circle.dashed"
        }
    }
}

/// Runs question generation for a saved note in the background, at most once at a time per note, so
/// C2's save never waits on (or navigates into) generation and opening C3 mid-run joins the same run
/// instead of generating twice. State is in memory only.
@Observable final class KnowhowPracticeQueue {
    static let shared = KnowhowPracticeQueue()

    private(set) var preparing: Set<String> = []
    private(set) var outcomes: [String: KnowhowPracticeResult] = [:]
    @ObservationIgnored private var tasks: [String: Task<KnowhowPracticeResult, Never>] = [:]

    /// Fire-and-forget, right after a successful save.
    func start(_ nugget: Nugget, services: AppServices) {
        Task { _ = await run(nugget, services: services) }
    }

    /// Joins a run already in flight for this note, or starts one.
    func run(_ nugget: Nugget, services: AppServices) async -> KnowhowPracticeResult {
        if let inFlight = tasks[nugget.id] { return await inFlight.value }
        preparing.insert(nugget.id)
        let task = Task { await Self.makePracticeQuestions(for: nugget, services: services) }
        tasks[nugget.id] = task
        let result = await task.value
        tasks[nugget.id] = nil
        preparing.remove(nugget.id)
        outcomes[nugget.id] = result
        return result
    }

    func status(for nugget: Nugget, questions: [Question]) -> KnowhowPracticeStatus {
        if preparing.contains(nugget.id) { return .preparing }
        let mine = NuggetDisplay.questions(for: nugget, in: questions)
        let active = mine.filter { $0.retiredReason == nil }.count
        if active > 0 { return .ready(active) }
        if !mine.isEmpty { return .removed }
        guard let outcome = outcomes[nugget.id] else { return .notYet }
        switch outcome.error {
        case .noKey?, .acknowledgementLapsed?: return .needsAI
        case .offline?, .rateLimited?, .server?: return .unreachable
        case .badOutput?, nil: return outcome.allRemoved ? .removed : .nonePassed
        }
    }

    /// K1 card, C3 "Make practice questions": an `own-notes` Source + one Passage, a `nugget-<id>`
    /// Concept, then `Generator.generateVerified` (the grounding wall). **Idempotent:** a note that
    /// already has questions (even removed ones) is never generated again.
    static func makePracticeQuestions(for nugget: Nugget, services: AppServices) async -> KnowhowPracticeResult {
        let existing = NuggetDisplay.questions(for: nugget, in: await services.repos.questions.all())
        if !existing.isEmpty {
            let active = existing.filter { $0.retiredReason == nil }
            return KnowhowPracticeResult(questions: active, error: nil, allRemoved: active.isEmpty)
        }

        let source = NuggetDisplay.source(for: nugget, now: services.clock.now)
        let passage = NuggetDisplay.passage(for: nugget)
        await services.repos.sources.add(source, passages: [passage])

        let concept = Concept(id: NuggetDisplay.conceptId(for: nugget), statement: NuggetDisplay.mainText(of: nugget),
                              domain: nugget.tags.dealType ?? "Practice", topic: nugget.tags.clauseFamily ?? "Knowhow",
                              passageIds: [passage.id], sourceIds: [source.id], status: .active)
        await services.repos.concepts.upsert([concept])

        let llm = KnowhowRecordingLLM(inner: services.ai)
        let generated = await Generator.generateVerified(concept: concept, source: source, passages: [passage],
                                                          formats: [.issueSpot, .rule], llm: llm,
                                                          now: services.clock.now)
        let error = await llm.recorder.first
        if !generated.isEmpty {
            await services.repos.questions.add(generated)
            NSLog("[Knowhow] %d practice questions for nugget %@", generated.count, nugget.id)
        } else if let error {
            NSLog("[Knowhow] generation failed for nugget %@: %@", nugget.id, String(describing: error))
        } else {
            NSLog("[Knowhow] 0 passed the checks for nugget %@", nugget.id)
        }
        return KnowhowPracticeResult(questions: generated, error: generated.isEmpty ? error : nil)
    }
}
