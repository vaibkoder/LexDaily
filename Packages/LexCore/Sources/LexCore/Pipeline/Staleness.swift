import Foundation

/// Invariant 2: a source past its as-at horizon, or superseded, pauses its concepts (`.stale`).
/// The authority for concept staleness; `Generator` keeps its own copy only for question currency notes.
public enum Staleness {
    /// Review horizon in months from the source's as-at date. nil = never goes stale on age (own notes).
    public static func horizonMonths(_ type: SourceType) -> Int? {
        switch type {
        case .statute, .clientAlert: 12
        case .guidance, .caseNote: 24
        case .textbook, .precedent: 36
        case .ownNotes: nil
        }
    }

    /// Superseded, or past its horizon. Seed sources are never stale here: the seed bank's own
    /// `currency` flags cover them.
    public static func isStale(_ source: Source, now: Date) -> Bool {
        guard !source.isSeed else { return false }
        if source.supersededBy != nil { return true }
        guard let months = horizonMonths(source.type),
              let limit = calendar.date(byAdding: .month, value: months, to: source.asAt) else { return false }
        return now > limit
    }

    /// Returns changed concepts only; seed sources are skipped.
    /// An `.active` or `.proposed` concept citing any stale source becomes `.stale`. One-way: nothing is
    /// revived here (a refreshed source is re-extracted and re-triaged).
    public static func apply(sources: [Source], concepts: [Concept], now: Date) -> [Concept] {
        let staleIds = Set(sources.filter { isStale($0, now: now) }.map(\.id))
        guard !staleIds.isEmpty else { return [] }
        return concepts.compactMap { c in
            guard c.status == .active || c.status == .proposed,
                  c.sourceIds.contains(where: staleIds.contains) else { return nil }
            var changed = c
            changed.status = .stale
            NSLog("%@", "[Pipeline] concept \(c.id) paused: a source is superseded or past its horizon")
            return changed
        }
    }

    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Singapore") ?? .current
        return cal
    }()
}
