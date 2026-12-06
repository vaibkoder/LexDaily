import Foundation
import FSRS

/// One FSRS card per concept. Wraps swift-fsrs (pinned to `main@4fbaf20`, the revision that makes
/// `FSRS.init`, `next` and `getRetrievability` public — see tech-facts §1). This is the only file in
/// `Scheduling/` that imports `FSRS`; the `ConceptState` ⇄ `Card` and `ReviewRating` ⇄ `Rating`
/// mappings live here, out of the way of the rest of the module.
public struct FSRSScheduler: Sendable {
    private let fsrs: FSRS

    public init() {
        fsrs = FSRS(parameters: FSRSParameters(w: FSRSDefaults.defaultWv6, enableShortTerm: false))
    }

    public func newState(conceptId: String, now: Date) -> ConceptState {
        ConceptState(conceptId: conceptId, stability: 0, difficulty: 0, due: now,
                     reps: 0, lapses: 0, lastReview: nil, phase: .new)
    }

    public func apply(_ r: ReviewRating, to s: ConceptState, at now: Date) -> ConceptState {
        let card = Self.toCard(s)
        let rating = Self.toFSRSRating(r)
        do {
            let result = try fsrs.next(card: card, now: now, grade: rating)
            return Self.toConceptState(conceptId: s.conceptId, card: result.card)
        } catch {
            // `next` only throws for `.manual`, which `toFSRSRating` never produces (see below).
            assertionFailure("FSRS.next threw for a non-manual rating: \(error)")
            return s
        }
    }

    /// nil = never reviewed (phase .new). Delegates to swift-fsrs's `getRetrievability`
    /// (FSRS-6 forgetting curve, since `FSRSDefaults.defaultWv6` is 21-length) rather than
    /// the hand-written FSRS-5 curve W0b used as a placeholder.
    public func retrievability(_ s: ConceptState, at now: Date) -> Double? {
        guard s.phase != .new, s.lastReview != nil else { return nil }
        return fsrs.getRetrievability(card: Self.toCard(s), now: now).number
    }

    // MARK: - ConceptState ⇄ Card

    private static func toCard(_ s: ConceptState) -> Card {
        Card(due: s.due, stability: s.stability, difficulty: s.difficulty,
             reps: s.reps, lapses: s.lapses, state: toCardState(s.phase), lastReview: s.lastReview)
    }

    private static func toConceptState(conceptId: String, card: Card) -> ConceptState {
        ConceptState(conceptId: conceptId, stability: card.stability, difficulty: card.difficulty,
                     due: card.due, reps: card.reps, lapses: card.lapses, lastReview: card.lastReview,
                     phase: toPhase(card.state))
    }

    private static func toCardState(_ phase: FSRSPhase) -> CardState {
        switch phase {
        case .new: return .new
        case .learning: return .learning
        case .review: return .review
        case .relearning: return .relearning
        }
    }

    private static func toPhase(_ state: CardState) -> FSRSPhase {
        switch state {
        case .new: return .new
        case .learning: return .learning
        case .review: return .review
        case .relearning: return .relearning
        }
    }

    /// `ReviewRating` (again=1, hard=2, good=3, easy=4) and swift-fsrs's `Rating` share those raw
    /// values; `Rating` additionally has `.manual` (0), which no `ReviewRating` case maps to, so this
    /// is total and never produces `.manual`.
    private static func toFSRSRating(_ r: ReviewRating) -> Rating {
        Rating(rawValue: r.rawValue) ?? .again
    }
}
