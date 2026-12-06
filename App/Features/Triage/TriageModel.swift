import Foundation
import LexCore

// L2b — E4 Concept triage: in-memory state for one source's proposal queue as the user swipes
// keep/edit/drop. Nothing is scheduled until a concept is kept (`.active`) — `TriageView` is the
// only thing that persists (`ConceptRepository.upsert`); this model just tracks the queue and
// applies the redaction pass an edit needs before that upsert (architecture §8, item 5).

/// Where `TriageView` is in the E4 flow.
enum TriagePhase: Equatable {
    case loading
    /// The 30-day acknowledgement has lapsed and the sheet was closed without renewing it.
    case needsAcknowledgement
    /// No source, or extraction found nothing to review.
    case empty
    case triage
    /// The queue is empty; "Make questions" is the next step.
    case readyToGenerate
    case generating
    case summary(passed: Int, dropped: Int)
}

@Observable final class TriageModel {
    private(set) var phase: TriagePhase = .loading
    private(set) var source: Source?
    private(set) var passages: [Passage] = []
    private(set) var queue: [ConceptProposal] = []
    private(set) var totalCount = 0
    private(set) var keptConcepts: [Concept] = []
    private(set) var droppedCount = 0
    private var aliases: [AliasEntry] = []

    /// The card on top of the stack, edited in place until `saveEdit`/`cancelEdit`.
    var editing: EditDraft?

    struct EditDraft {
        var proposal: ConceptProposal
        var statement: String
        var topic: String
    }

    var currentProposal: ConceptProposal? { queue.first }

    /// 1-based position of the top card among the ones originally proposed (screens.md "14/62").
    var currentPosition: Int { totalCount - queue.count + 1 }

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(totalCount - queue.count) / Double(totalCount)
    }

    func passage(id: String) -> Passage? { passages.first { $0.id == id } }

    // MARK: - Load

    func needsAcknowledgement() { phase = .needsAcknowledgement }

    func resumeLoading() { phase = .loading }

    func finishLoad(source: Source?, passages: [Passage], proposals: [ConceptProposal], aliases: [AliasEntry]) {
        self.source = source
        self.passages = passages
        self.aliases = aliases
        queue = proposals
        totalCount = proposals.count
        phase = proposals.isEmpty ? .empty : .triage
    }

    // MARK: - Swipe / button actions (return the concept to persist, or nil if there was nothing to do)

    @discardableResult
    func keepTop() -> Concept? {
        guard var concept = queue.first?.concept else { return nil }
        concept.status = .active
        keptConcepts.append(concept)
        advance()
        return concept
    }

    @discardableResult
    func dropTop() -> Concept? {
        guard var concept = queue.first?.concept else { return nil }
        concept.status = .retired
        droppedCount += 1
        advance()
        return concept
    }

    func startEdit() {
        guard let proposal = queue.first else { return }
        editing = EditDraft(proposal: proposal, statement: proposal.concept.statement, topic: proposal.concept.topic)
    }

    func cancelEdit() { editing = nil }

    /// Invariant 3/5: the edited statement/topic is redacted here, before the caller upserts it.
    @discardableResult
    func saveEdit() -> Concept? {
        guard let draft = editing else { return nil }
        var concept = draft.proposal.concept
        concept.statement = Redactor.redact(draft.statement, aliases: aliases, extraTerms: [], keepOriginal: []).redacted.value
        concept.topic = Redactor.redact(draft.topic, aliases: aliases, extraTerms: [], keepOriginal: []).redacted.value
        concept.status = .active
        keptConcepts.append(concept)
        editing = nil
        advance()
        return concept
    }

    private func advance() {
        guard !queue.isEmpty else { return }
        queue.removeFirst()
        if queue.isEmpty { phase = .readyToGenerate }
    }

    // MARK: - Make questions

    func startGenerating() { phase = .generating }

    func finishGenerating(passed: Int, attempted: Int) {
        phase = .summary(passed: passed, dropped: max(0, attempted - passed))
    }

    /// `-screen E4:summary`: keeps every remaining card so the jump can reach the summary
    /// without tapping through the stack. Returns the concepts to persist.
    func keepAllForDemo() -> [Concept] {
        var kept: [Concept] = []
        while queue.first != nil, let c = keepTop() { kept.append(c) }
        return kept
    }
}
