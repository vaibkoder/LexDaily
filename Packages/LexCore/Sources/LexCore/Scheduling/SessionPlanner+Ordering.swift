import Foundation

/// Block filling, the budget drop-order, and the domain/confusable placement rules from §10. Operates
/// on the tier + shortest-timeSec ordered `Candidate` list `SessionPlanner.plan` builds.
///
/// Budget rules (authoritative over §10's shorter wording):
///  (a) Σ timeSec ≤ the mode's budget, always.
///  (b) Yesterday's confidently-wrong items (sure + again, tier 0) are served first within their block,
///      up to 3, even when they share a one-slot format: an extra one rides in its format's block and
///      takes a warm-up-sized slot (one fewer warm-up). Any beyond 3 roll to the next session.
///  (c) Drop order when over budget, largest first within each step:
///      1. new-tier warm-ups → 2. probes (rust/coverage) → 3. clinic → 4. overdue warm-ups →
///      5. anything else not confidently-wrong (the lists above don't name the plain scenario/explain
///         items; this step also lifts the warm-up floor) → 6. confidently-wrong beyond the first →
///      7. the first confidently-wrong, only if it alone exceeds the budget.
///      Steps 1–4 keep the ≥ 2 warm-up floor. A confusable partner riding along with a higher-priority
///      warm-up is dropped at its anchor's priority, and a warm-up whose partner is present goes last
///      within its step.
extension SessionPlanner {
    static let confidentlyWrongCap = 3
    private static let singleFormats: [(QuestionFormat, SessionBlock)] =
        [(.issueSpot, .scenario), (.clauseClinic, .clinic), (.explainIt, .explain)]

    /// A candidate placed in a block.
    private struct Placed {
        var candidate: Candidate
        var block: SessionBlock
        var timeSec: Int { candidate.question.timeSec }
        var isConfidentlyWrong: Bool { candidate.tier == 0 }
    }

    static func assembleSession(mode: SessionMode, budget: Int, candidates: [Candidate]) -> [SessionItem] {
        let pool = mode == .maintenance ? candidates.filter { warmUpFormats.contains($0.question.format) } : candidates

        // (b) One question per confidently-wrong concept, up to the cap; the rest roll over (excluded).
        var seenWrong = Set<String>()
        var confidentlyWrong: [Candidate] = []
        for c in pool where c.tier == 0 && seenWrong.insert(c.conceptId).inserted
                            && confidentlyWrong.count < confidentlyWrongCap {
            confidentlyWrong.append(c)
        }
        let rest = pool.filter { $0.tier != 0 }
        var warmUpPool = rest.filter { warmUpFormats.contains($0.question.format) }
        var singlePool = rest.filter { !warmUpFormats.contains($0.question.format) }

        var placed: [Placed] = []
        if mode == .maintenance {
            // Warm-up only: take in priority order while it fits (the drop pass below is then a no-op).
            var total = 0
            for c in confidentlyWrong + warmUpPool where total + c.question.timeSec <= budget {
                placed.append(Placed(candidate: c, block: .warmUp))
                total += c.question.timeSec
            }
        } else {
            placed = selectDaily(confidentlyWrong: confidentlyWrong, warmUpPool: &warmUpPool, singlePool: &singlePool)
        }
        dropOverBudget(&placed, budget: budget, maintenance: mode == .maintenance)

        // Warm-ups: confidently-wrong first (fixed prefix), then domain interleave + confusable placement.
        let warm = placed.filter { $0.block == .warmUp }.map(\.candidate)
        let wrongPrefix = warm.filter { $0.tier == 0 }
        var ordered = wrongPrefix + warm.filter { $0.tier != 0 }
        ordered = interleaveDomains(ordered, fixedPrefix: wrongPrefix.count)
        ordered = placeConfusablePairsNearby(ordered, fixedPrefix: wrongPrefix.count)

        var items = ordered.map { toItem($0, block: .warmUp) }
        for (_, block) in singleFormats {
            let inBlock = placed.filter { $0.block == block }
            let sorted = inBlock.filter(\.isConfidentlyWrong) + inBlock.filter { !$0.isConfidentlyWrong }
            items += sorted.map { toItem($0.candidate, block: block) }
        }
        return items
    }

    /// Daily/sprint block filling: confidently-wrong first, one of each free-text format (a missing one
    /// backfills as an extra warm-up), warm-ups up to target, then confusable partners pulled in.
    private static func selectDaily(confidentlyWrong: [Candidate], warmUpPool: inout [Candidate],
                                    singlePool: inout [Candidate]) -> [Placed] {
        var placed: [Placed] = []
        var extras = 0
        for c in confidentlyWrong {
            if let block = singleFormats.first(where: { $0.0 == c.question.format })?.1 {
                if placed.contains(where: { $0.block == block }) { extras += 1 }
                placed.append(Placed(candidate: c, block: block))
            } else {
                placed.append(Placed(candidate: c, block: .warmUp))
            }
        }
        var backfill = 0
        for (format, block) in singleFormats where !placed.contains(where: { $0.block == block }) {
            if let i = singlePool.firstIndex(where: { $0.question.format == format }) {
                placed.append(Placed(candidate: singlePool.remove(at: i), block: block))
            } else {
                backfill += 1
            }
        }

        let target = max(warmUpTarget + backfill - extras, warmUpFloor)
        while !warmUpPool.isEmpty, placed.filter({ $0.block == .warmUp }).count < target {
            placed.append(Placed(candidate: warmUpPool.removeFirst(), block: .warmUp))
        }

        // A confusable pair's other half is pulled in too, when it's an eligible warm-up candidate
        // that wasn't already selected — "where block order allows" (both members are warm-ups here).
        for p in placed where p.block == .warmUp {
            guard let partnerId = p.candidate.question.confusableWith,
                  !placed.contains(where: { $0.candidate.question.id == partnerId }),
                  let j = warmUpPool.firstIndex(where: { $0.question.id == partnerId }) else { continue }
            placed.append(Placed(candidate: warmUpPool.remove(at: j), block: .warmUp))
        }
        return placed
    }

    /// Rule (c) above. Each step removes its largest eligible item until the total fits.
    private static func dropOverBudget(_ placed: inout [Placed], budget: Int, maintenance: Bool) {
        func total() -> Int { placed.reduce(0) { $0 + $1.timeSec } }
        let floor = maintenance ? 0 : warmUpFloor

        func partnerTier(_ p: Placed) -> Int? {
            guard let id = p.candidate.question.confusableWith else { return nil }
            return placed.first { $0.block == .warmUp && $0.candidate.question.id == id }?.candidate.tier
        }
        /// A warm-up's priority is its own tier, or its present confusable partner's if that's higher.
        func effectiveTier(_ p: Placed) -> Int {
            guard p.block == .warmUp, let t = partnerTier(p) else { return p.candidate.tier }
            return min(p.candidate.tier, t)
        }
        func drop(respectFloor: Bool, _ eligible: (Placed) -> Bool) {
            while total() > budget {
                let warmCount = placed.filter { $0.block == .warmUp }.count
                let pool = placed.indices.filter { i in
                    eligible(placed[i]) && (!respectFloor || placed[i].block != .warmUp || warmCount > floor)
                }
                let loners = pool.filter { partnerTier(placed[$0]) == nil }
                let choice = loners.isEmpty ? pool : loners
                guard let victim = choice.max(by: { placed[$0].timeSec < placed[$1].timeSec }) else { return }
                placed.remove(at: victim)
            }
        }

        drop(respectFloor: true) { $0.block == .warmUp && effectiveTier($0) == 4 }                  // 1
        drop(respectFloor: true) { $0.candidate.probe == .rust || $0.candidate.probe == .coverage } // 2
        drop(respectFloor: true) { $0.block == .clinic && !$0.isConfidentlyWrong }                  // 3
        drop(respectFloor: true) { $0.block == .warmUp && !$0.isConfidentlyWrong }                  // 4
        drop(respectFloor: false) { !$0.isConfidentlyWrong }                                        // 5
        while total() > budget, let last = placed.lastIndex(where: \.isConfidentlyWrong),          // 6, 7
              placed.filter(\.isConfidentlyWrong).count > 1 || placed[last].timeSec > budget {
            placed.remove(at: last)
        }
    }

    /// Best-effort reorder so no two consecutive items share a domain: at each position, pull the
    /// nearest later item with a different domain from the previous one forward when the next one
    /// would repeat it. Not always achievable ("where avoidable"). Items before `fixedPrefix` stay put.
    private static func interleaveDomains(_ items: [Candidate], fixedPrefix: Int) -> [Candidate] {
        var result = items
        let start = max(1, fixedPrefix)
        guard result.count > start else { return result }
        for i in start..<result.count {
            guard result[i].question.domain == result[i - 1].question.domain else { continue }
            if let j = ((i + 1)..<result.count).first(where: { result[$0].question.domain != result[i - 1].question.domain }) {
                result.swapAt(i, j)
            }
        }
        return result
    }

    /// §10: a confusable pair within 2 items of each other. Moves the second member of any pair that
    /// ended up further apart to just after the first (never into or out of the fixed prefix).
    private static func placeConfusablePairsNearby(_ items: [Candidate], fixedPrefix: Int) -> [Candidate] {
        var result = items
        for i in 0..<result.count {
            guard let partnerId = result[i].question.confusableWith,
                  let j = result.firstIndex(where: { $0.question.id == partnerId }),
                  j >= fixedPrefix, abs(j - i) > 2 else { continue }
            let partner = result.remove(at: j)
            let insertAt = min(max(i + 1, fixedPrefix), result.count)
            result.insert(partner, at: insertAt)
        }
        return result
    }

    private static func toItem(_ candidate: Candidate, block: SessionBlock) -> SessionItem {
        SessionItem(id: candidate.question.id, question: candidate.question, block: block, probe: candidate.probe)
    }
}
