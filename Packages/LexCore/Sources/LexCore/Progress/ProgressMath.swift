import Foundation

/// Pure functions. Calendar is always Asia/Singapore with weeks starting Monday (the caller's `LexClock.calendar`);
/// nothing here reads the system calendar or `Date()` directly.
public enum ProgressMath {
    // MARK: - Streak (read-only)

    /// Consecutive finished weeks meeting `settings.weeklyTargetDays`. The current week never breaks the
    /// streak; `pausedWeeks` (deal mode) neither count nor break it; `frozenWeeks` count as kept.
    public static func streak(sessions: [SessionRecord], settings: AppSettings, quests: QuestState,
                              now: Date, calendar: Calendar) -> StreakSummary {
        let currentWeekStart = weekStart(for: now, calendar: calendar)
        let daysThisWeek = daysCompleted(weekStart: currentWeekStart, sessions: sessions, calendar: calendar)

        let earliestWeekStart: Date? = sessions.compactMap { s -> Date? in
            guard s.completed else { return nil }
            return weekStart(for: s.endedAt ?? s.startedAt, calendar: calendar)
        }.min()

        func isFrozen(_ ws: Date) -> Bool { quests.frozenWeeks.contains { calendar.isDate($0, inSameDayAs: ws) } }
        func isPaused(_ ws: Date) -> Bool { quests.pausedWeeks.contains { calendar.isDate($0, inSameDayAs: ws) } }

        var weeks = 0
        var recentWeeks: [WeekState] = [.inProgress(days: daysThisWeek)]
        var cursor = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeekStart) ?? currentWeekStart

        while let earliest = earliestWeekStart, cursor >= earliest {
            if isFrozen(cursor) {
                weeks += 1
                recentWeeks.insert(.frozen, at: 0)
            } else if isPaused(cursor) {
                recentWeeks.insert(.paused, at: 0)
            } else if daysCompleted(weekStart: cursor, sessions: sessions, calendar: calendar) >= settings.weeklyTargetDays {
                weeks += 1
                recentWeeks.insert(.hit, at: 0)
            } else {
                recentWeeks.insert(.missed, at: 0)
                break
            }
            guard let prev = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = prev
        }

        return StreakSummary(weeks: weeks, target: settings.weeklyTargetDays, daysThisWeek: daysThisWeek,
                             freezesBanked: quests.freezesBanked, recentWeeks: recentWeeks)
    }

    // MARK: - Weekly quest roll

    /// Rolls `s` forward to `now`'s week: a missed week consumes a banked freeze (→ `frozenWeeks`); a
    /// deal-mode week is recorded in `pausedWeeks`; then (re)computes 3 deterministic quests for the
    /// current week from live data, and banks at most one freeze a week (cap 2) once all 3 are done.
    public static func refreshQuests(_ s: QuestState?, sessions: [SessionRecord], events: [ReviewEvent],
                                     nuggets: [Nugget], matters: [Matter], settings: AppSettings,
                                     now: Date, calendar: Calendar) -> QuestState {
        let currentWeekStart = weekStart(for: now, calendar: calendar)
        var state = s ?? QuestState(weekStart: currentWeekStart, quests: [])

        while state.weekStart < currentWeekStart {
            let closingStart = state.weekStart
            if isDealModeActive(closingStart, settings: settings, calendar: calendar) {
                if !state.pausedWeeks.contains(where: { calendar.isDate($0, inSameDayAs: closingStart) }) {
                    state.pausedWeeks.append(closingStart)
                }
            } else if daysCompleted(weekStart: closingStart, sessions: sessions, calendar: calendar) < settings.weeklyTargetDays {
                if state.freezesBanked > 0 {
                    state.freezesBanked -= 1
                    state.frozenWeeks.append(closingStart)
                }
                // else: missed with no freeze to spend — nothing to record; `streak` derives the miss
                // from the absence of this week in `frozenWeeks`/`pausedWeeks`.
            }
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: closingStart) else { break }
            state.weekStart = next
            state.bankedForWeek = nil
        }

        state.quests = makeQuests(weekStart: currentWeekStart, sessions: sessions, events: events,
                                  nuggets: nuggets, matters: matters, settings: settings, calendar: calendar)

        let allDone = !state.quests.isEmpty && state.quests.allSatisfy { $0.progress >= $0.target }
        if allDone, state.bankedForWeek != currentWeekStart {
            state.freezesBanked = min(state.freezesBanked + 1, 2)
            state.bankedForWeek = currentWeekStart
        }

        return state
    }

    /// The 3 deterministic weekly quests: a session-days quest, a debrief quest (progress read from
    /// `matters[].lastDebriefAt`, since transcripts are deleted by default) and a knowhow-nugget quest.
    private static func makeQuests(weekStart: Date, sessions: [SessionRecord], events: [ReviewEvent],
                                   nuggets: [Nugget], matters: [Matter], settings: AppSettings,
                                   calendar: Calendar) -> [Quest] {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: weekStart) else { return [] }
        func inWeek(_ d: Date) -> Bool { d >= interval.start && d < interval.end }

        let sessionTarget = max(settings.weeklyTargetDays, 1)
        let sessionProgress = daysCompleted(weekStart: weekStart, sessions: sessions, calendar: calendar)

        let debriefTarget = 1
        let debriefProgress = matters.contains { m in m.active && m.lastDebriefAt.map(inWeek) == true } ? 1 : 0

        let nuggetTarget = 2
        let nuggetProgress = min(nuggets.filter { inWeek($0.createdAt) }.count, nuggetTarget)

        return [
            Quest(id: QuestKind.sessions.rawValue, kind: .sessions, target: sessionTarget, progress: sessionProgress),
            Quest(id: QuestKind.debrief.rawValue, kind: .debrief, target: debriefTarget, progress: debriefProgress),
            Quest(id: QuestKind.logNugget.rawValue, kind: .logNugget, target: nuggetTarget, progress: nuggetProgress),
        ]
    }

    // MARK: - Week/day helpers (shared by streak and refreshQuests)

    static func weekStart(for date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
    }

    /// Distinct calendar days in the week starting `weekStart` on which a session completed (B8).
    private static func daysCompleted(weekStart: Date, sessions: [SessionRecord], calendar: Calendar) -> Int {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: weekStart) else { return 0 }
        let days: Set<Date> = Set(sessions.compactMap { s -> Date? in
            guard s.completed else { return nil }
            let at = s.endedAt ?? s.startedAt
            guard at >= interval.start, at < interval.end else { return nil }
            return calendar.startOfDay(for: at)
        })
        return days.count
    }

    private static func isDealModeActive(_ weekStart: Date, settings: AppSettings, calendar: Calendar) -> Bool {
        guard let until = settings.dealModeUntil,
              let interval = calendar.dateInterval(of: .weekOfYear, for: weekStart) else { return false }
        return until > interval.start
    }

    // MARK: - Path, map, coverage, confidently-wrong, rhythm

    /// One node per topic in `domain`. `isCurrent` marks the lowest-freshness reviewed (non-paused) node,
    /// since REFRESH goes there.
    public static func pathNodes(domain: String, concepts: [Concept], states: [String: ConceptState],
                                 now: Date) -> [PathNode] {
        let scheduler = FSRSScheduler()
        let relevant = concepts.filter { $0.domain == domain && $0.status != .retired }

        var order: [String] = []
        var byTopic: [String: [Concept]] = [:]
        for c in relevant {
            if byTopic[c.topic] == nil { order.append(c.topic) }
            byTopic[c.topic, default: []].append(c)
        }

        var nodes: [PathNode] = order.map { topic in
            let group = byTopic[topic] ?? []
            let hasStale = group.contains { $0.status == .stale }
            let rs = group.compactMap { c in states[c.id].flatMap { scheduler.retrievability($0, at: now) } }
            let freshness = rs.isEmpty ? nil : rs.reduce(0, +) / Double(rs.count)

            let state: NodeState
            if hasStale {
                state = .paused
            } else if let f = freshness {
                state = f >= 0.9 ? .fresh : (f >= 0.7 ? .fading : .rusty)
            } else {
                state = .new
            }
            return PathNode(domain: domain, topic: topic, state: state, freshness: freshness,
                            conceptIds: group.map(\.id), isCurrent: false)
        }

        if let lowest = nodes.indices
            .filter({ nodes[$0].state != .paused && nodes[$0].state != .new })
            .min(by: { (nodes[$0].freshness ?? 1) < (nodes[$1].freshness ?? 1) }) {
            nodes[lowest].isCurrent = true
        }

        return nodes
    }

    /// Law = domain, practice = the first `practiceTags` value (or "General").
    public static func freshnessMap(concepts: [Concept], states: [String: ConceptState], now: Date) -> [MapTile] {
        let scheduler = FSRSScheduler()
        let relevant = concepts.filter { $0.status != .retired }

        var order: [(law: String, practice: String)] = []
        var groups: [String: [Concept]] = [:]
        for c in relevant {
            let practice = c.practiceTags.first ?? "General"
            let key = "\(c.domain)\u{1}\(practice)"
            if groups[key] == nil { order.append((c.domain, practice)) }
            groups[key, default: []].append(c)
        }

        return order.map { pair in
            let key = "\(pair.law)\u{1}\(pair.practice)"
            let group = groups[key] ?? []
            let rs = group.compactMap { c in states[c.id].flatMap { scheduler.retrievability($0, at: now) } }
            let freshness = rs.isEmpty ? nil : rs.reduce(0, +) / Double(rs.count)
            return MapTile(law: pair.law, practice: pair.practice, freshness: freshness, conceptIds: group.map(\.id))
        }
    }

    /// % of active concepts reviewed in the last 90 days, per domain, plus never-tested counts.
    public static func coverage(concepts: [Concept], events: [ReviewEvent], now: Date) -> [CoverageRow] {
        let active = concepts.filter { $0.status == .active }
        let cutoff = now.addingTimeInterval(-90 * 86_400)

        var lastReviewed: [String: Date] = [:]
        for e in events {
            for conceptId in e.conceptRatings.keys where (lastReviewed[conceptId].map { $0 < e.answeredAt } ?? true) {
                lastReviewed[conceptId] = e.answeredAt
            }
        }

        var order: [String] = []
        var byDomain: [String: [Concept]] = [:]
        for c in active {
            if byDomain[c.domain] == nil { order.append(c.domain) }
            byDomain[c.domain, default: []].append(c)
        }

        return order.map { domain in
            let group = byDomain[domain] ?? []
            let reviewed = group.filter { c in
                guard let last = lastReviewed[c.id] else { return false }
                return last >= cutoff && last <= now
            }.count
            let neverTested = group.filter { lastReviewed[$0.id] == nil }.count
            let fraction = group.isEmpty ? 0 : Double(reviewed) / Double(group.count)
            return CoverageRow(domain: domain, reviewed90d: fraction, neverTested: neverTested)
        }
    }

    /// Questions answered "sure" and rated again (§10's confidently wrong, via `RatingMapper`): the most
    /// useful private list in the app, newest first. Duplicate question ids keep the first.
    public static func confidentlyWrong(events: [ReviewEvent], questions: [Question]) -> [Question] {
        let byId = Dictionary(questions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        let wrongEvents = events
            .filter { e in
                !e.overridden && e.conceptRatings.values.contains {
                    RatingMapper.isConfidentlyWrong(confidence: e.confidence, rating: $0)
                }
            }
            .sorted { $0.answeredAt > $1.answeredAt }

        var seen = Set<String>()
        var result: [Question] = []
        for e in wrongEvents {
            guard seen.insert(e.questionId).inserted, let q = byId[e.questionId] else { continue }
            result.append(q)
        }
        return result
    }

    /// `[week][day]` (Monday…Sunday), oldest week first, capped at 2 ("2+ sessions").
    public static func rhythm(sessions: [SessionRecord], weeks: Int, now: Date, calendar: Calendar) -> [[Int]] {
        guard weeks > 0 else { return [] }
        let currentWeekStart = weekStart(for: now, calendar: calendar)

        var countByDay: [Date: Int] = [:]
        for s in sessions where s.completed {
            let day = calendar.startOfDay(for: s.endedAt ?? s.startedAt)
            countByDay[day, default: 0] += 1
        }

        var result: [[Int]] = []
        for weekOffset in stride(from: weeks - 1, through: 0, by: -1) {
            guard let ws = calendar.date(byAdding: .weekOfYear, value: -weekOffset, to: currentWeekStart) else {
                result.append(Array(repeating: 0, count: 7))
                continue
            }
            var days: [Int] = []
            for dayOffset in 0..<7 {
                let day = calendar.date(byAdding: .day, value: dayOffset, to: ws) ?? ws
                days.append(min(countByDay[calendar.startOfDay(for: day)] ?? 0, 2))
            }
            result.append(days)
        }
        return result
    }
}
