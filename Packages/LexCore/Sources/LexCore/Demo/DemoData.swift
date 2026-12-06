import Foundation

/// Deterministic demo data (P1 owns this file; K1/K2/L1 own their extension files).
public enum DemoData {
    /// Writes settings (onboarded, default areas) and an acknowledgement at `now`, then the feature seeds.
    public static func seedAll(into r: Repositories, now: Date) async {
        await r.settings.update { s in
            s.onboarded = true
            s.areas = Taxonomy.defaultAreaKeys
        }
        await r.settings.acknowledge(at: now)
        await seedHistory(into: r, now: now)
        await seedKnowhow(r, now: now)
        await seedDebrief(r, now: now)
        await seedLibrary(r, now: now)
    }

    // MARK: - 12 weeks of session/event history

    private static func sgCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Singapore")!
        cal.firstWeekday = 2
        return cal
    }

    /// 12 weeks of sessions/events over the 50 seed concepts: a current 3-week streak (the 3 full weeks
    /// right before `now`'s week are hit; the week before that misses, capping the streak at 3), sparser
    /// practice in the older 8 weeks, and 2 confidently-wrong answers yesterday. Each concept's LAST touch
    /// date, plus a stability solved to hit a target retrievability at `now`, gives a mix of fresh
    /// (R ≥ 0.9), fading (0.7–0.9) and rusty (< 0.7) concepts (§11); a handful are left untouched (`new`).
    private static func seedHistory(into r: Repositories, now: Date) async {
        let cal = sgCalendar()
        let concepts = await r.concepts.all()
        guard concepts.count >= 25 else { return }   // this demo history is built for the seed bank
        let questions = await r.questions.all()
        let byId = Dictionary(uniqueKeysWithValues: questions.map { ($0.id, $0) })

        // Split each seeded area's own concepts into fresh/fading/rusty/new, rather than slicing the
        // combined array (which put a whole domain in one bucket). Data protection's items come first in
        // each bucket, so `fresh.prefix(2)` is the first two Data protection seeds for B8's
        // confidently-wrong pair below.
        func split(_ pool: [Concept], _ freshN: Int, _ fadingN: Int, _ rustyN: Int) -> (fresh: [Concept], fading: [Concept], rusty: [Concept], new: [Concept]) {
            var i = 0
            func take(_ n: Int) -> [Concept] {
                defer { i += n }
                return Array(pool[min(i, pool.count)..<min(i + n, pool.count)])
            }
            return (take(freshN), take(fadingN), take(rustyN), Array(pool[min(i, pool.count)...]))
        }
        let dataProtection = concepts.filter { $0.domain == "Data protection" }
        let ip = concepts.filter { $0.domain == "Intellectual property" }
        let dpSplit = split(dataProtection, 4, 3, 3)
        let ipSplit = split(ip, 6, 6, 6)
        let fresh = dpSplit.fresh + ipSplit.fresh
        let fading = dpSplit.fading + ipSplit.fading
        let rusty = dpSplit.rusty + ipSplit.rusty
        // The rest (dpSplit.new + ipSplit.new) are left untouched: they stay `new`.

        let currentWeekStart = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        func weekStart(_ weeksAgo: Int) -> Date {
            cal.date(byAdding: .weekOfYear, value: -weeksAgo, to: currentWeekStart) ?? currentWeekStart
        }
        func at(_ ws: Date, weekday offset: Int, hour: Int = 8) -> Date {
            let d = cal.date(byAdding: .day, value: offset, to: ws) ?? ws
            return cal.date(bySettingHour: hour, minute: 15, second: 0, of: d) ?? d
        }
        func rotate(_ pool: [Concept], _ dayIndex: Int, count: Int = 5) -> [Concept] {
            guard !pool.isEmpty else { return [] }
            let start = (dayIndex * count) % pool.count
            return (0..<count).map { pool[(start + $0) % pool.count] }
        }

        var lastTouch: [String: (date: Date, lapsed: Bool)] = [:]

        @discardableResult
        func runSession(at start: Date, items: [Concept], lapse: Set<String> = []) async -> SessionRecord {
            let rec = await r.sessions.start(mode: .daily, at: start)
            var t = start
            var ids: [String] = []
            for c in items {
                guard let q = byId[c.id] else { continue }
                let isLapse = lapse.contains(c.id)
                let shown = t
                let answered = t.addingTimeInterval(90)
                let rating: ReviewRating = isLapse ? .again : .good
                let e = ReviewEvent(id: UUID(), questionId: q.id, sessionId: rec.id, shownAt: shown,
                                    answeredAt: answered, activeSeconds: 90, confidence: .sure, response: nil,
                                    grader: .selfGraded, rubricHits: isLapse ? [] : Array(q.rubric.indices),
                                    conceptRatings: [c.id: rating], overridden: false, disputed: false)
                _ = await r.events.append(e)
                lastTouch[c.id] = (answered, isLapse)
                ids.append(q.id)
                t = answered.addingTimeInterval(30)
            }
            await r.sessions.finish(rec.id, completed: true, at: t, questionIds: ids)
            return rec
        }

        // Weeks 12 down to 5: sparse practice (2 days a week) on the "rusty" pool.
        var dayIndex = 0
        for w in stride(from: 12, through: 5, by: -1) {
            let ws = weekStart(w)
            for offset in [1, 4] {   // Tue, Fri
                await runSession(at: at(ws, weekday: offset), items: rotate(rusty, dayIndex))
                dayIndex += 1
            }
        }

        // Week 4: 3 days, covering the whole "fading" pool once — this is the week that breaks the streak.
        dayIndex = 0
        let week4 = weekStart(4)
        for offset in [0, 2, 4] {   // Mon, Wed, Fri
            await runSession(at: at(week4, weekday: offset), items: rotate(fading, dayIndex))
            dayIndex += 1
        }

        // Weeks 3, 2, 1: 5 days a week on the "fresh" pool — the current 3-week streak.
        dayIndex = 0
        for w in stride(from: 3, through: 1, by: -1) {
            let ws = weekStart(w)
            for offset in 0..<5 {   // Mon–Fri
                await runSession(at: at(ws, weekday: offset), items: rotate(fresh, dayIndex))
                dayIndex += 1
            }
        }

        // Yesterday: a short top-up session with 2 confidently-wrong answers (B8's promise).
        let yesterday = cal.date(byAdding: .day, value: -1, to: now) ?? now
        let yesterdayStart = cal.date(bySettingHour: 19, minute: 0, second: 0, of: yesterday) ?? yesterday
        let confidentlyWrongIds = Set(fresh.prefix(2).map(\.id))
        await runSession(at: yesterdayStart, items: Array(fresh.prefix(5)), lapse: confidentlyWrongIds)

        // Turn each concept's last touch into a ConceptState landing at the target retrievability bucket.
        func stability(elapsedDays days: Double, targetR: Double) -> Double {
            guard days > 0 else { return 20 }
            let denom = (1 / (targetR * targetR)) - 1
            guard denom > 0 else { return 20 }
            return max((19.0 / 81.0) * days / denom, 0.5)
        }
        let buckets: [([Concept], Double)] = [(fresh, 0.95), (fading, 0.8), (rusty, 0.45)]
        for (group, targetR) in buckets {
            for c in group {
                guard let touch = lastTouch[c.id] else { continue }
                let days = max(now.timeIntervalSince(touch.date) / 86_400, 0)
                let s = touch.lapsed ? 1.0 : stability(elapsedDays: days, targetR: targetR)
                let state = ConceptState(conceptId: c.id, stability: s, difficulty: 5,
                                         due: touch.date.addingTimeInterval(86_400 * max(s, 1)),
                                         reps: 3, lapses: touch.lapsed ? 1 : 0, lastReview: touch.date,
                                         phase: touch.lapsed ? .relearning : .review)
                await r.concepts.setState(state)
            }
        }
    }
}
