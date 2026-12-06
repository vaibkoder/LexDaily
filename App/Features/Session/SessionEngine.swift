import Foundation
import LexCore

/// Running totals for the B8 summary tiles (architecture §5.1 `ItemOutcome`, §10 rating rules).
struct SessionStats {
    var conceptsTouched: Set<String> = []
    var possiblePoints = 0
    var hitPoints = 0
    var freshnessBeforeSum = 0.0
    var freshnessAfterSum = 0.0
    var freshnessSamples = 0
    var confidentlyWrong = 0

    /// Average retrievability delta across every concept touched this session, as a whole percent.
    var freshnessDeltaPercent: Int {
        guard freshnessSamples > 0 else { return 0 }
        let before = freshnessBeforeSum / Double(freshnessSamples)
        let after = freshnessAfterSum / Double(freshnessSamples)
        return Int(((after - before) * 100).rounded())
    }

    /// % of rubric/MCQ points hit across the session (MCQ counts as one point).
    var keyPointsPercent: Int {
        guard possiblePoints > 0 else { return 100 }
        return Int((Double(hitPoints) / Double(possiblePoints) * 100).rounded())
    }
}

/// Shared item-outcome processing for `SessionRunnerView`'s interactive and `-autoplay` paths
/// (architecture §5.6, §10): `RatingMapper` → `FSRSScheduler.apply` → `setState`, `EventLog.append`
/// (every field; `shownAt`/`answeredAt` set by the caller), and a flagged question retired. Also the
/// shared B8/quest-roll bookkeeping (§11) once the session ends.
enum SessionEngine {
    /// Rates every concept the item touches, applies FSRS, appends the event, retires a flagged
    /// question, and returns `stats` folded with this outcome (for the B8 summary tiles).
    @MainActor
    static func process(_ item: SessionItem, outcome: ItemOutcome, shownAt: Date, answeredAt: Date,
                        sessionId: UUID, services: AppServices, stats: SessionStats) async -> SessionStats {
        var stats = stats
        let scheduler = FSRSScheduler()
        let ratings = RatingMapper.conceptRatings(question: item.question, outcome: outcome)

        for (conceptId, rating) in ratings {
            let states = await services.repos.concepts.states()
            let current = states[conceptId] ?? scheduler.newState(conceptId: conceptId, now: shownAt)
            let before = scheduler.retrievability(current, at: shownAt)
            let updated = scheduler.apply(rating, to: current, at: answeredAt)
            let after = scheduler.retrievability(updated, at: answeredAt)
            await services.repos.concepts.setState(updated)

            stats.conceptsTouched.insert(conceptId)
            if let before, let after {
                stats.freshnessBeforeSum += before
                stats.freshnessAfterSum += after
                stats.freshnessSamples += 1
            }
            if RatingMapper.isConfidentlyWrong(confidence: outcome.confidence, rating: rating) {
                stats.confidentlyWrong += 1
            }
        }

        if item.question.answerIndex != nil {
            stats.possiblePoints += 1
            stats.hitPoints += outcome.mcqCorrect == true ? 1 : 0
        } else if !item.question.rubric.isEmpty {
            stats.possiblePoints += item.question.rubric.count
            stats.hitPoints += outcome.rubricHits.count
        }

        let event = ReviewEvent(id: UUID(), questionId: item.question.id, sessionId: sessionId,
                                shownAt: shownAt, answeredAt: answeredAt, activeSeconds: outcome.activeSeconds,
                                confidence: outcome.confidence, response: outcome.response, grader: outcome.grader,
                                rubricHits: outcome.rubricHits, conceptRatings: ratings,
                                overridden: outcome.overridden, disputed: outcome.disputed, flag: outcome.flag)
        _ = await services.repos.events.append(event)

        if let flag = outcome.flag, flag == .wrongLaw || flag == .outOfDate {
            await services.repos.questions.retire(item.question.id, reason: flag.rawValue)
        }
        return stats
    }

    /// A synthesised self-grade outcome for `-autoplay`: every rubric point ticked, the MCQ marked
    /// correct, confidence "think so", 5 seconds (architecture §14).
    static func autoplayOutcome(for item: SessionItem) -> ItemOutcome {
        ItemOutcome(confidence: .thinkSo, response: item.question.answerIndex.map(String.init),
                   grader: .selfGraded, rubricHits: Array(item.question.rubric.indices),
                   mcqCorrect: item.question.answerIndex != nil ? true : nil, activeSeconds: 5)
    }

    /// End-of-session bookkeeping shared by the interactive and autoplay paths: finishes the
    /// `SessionRecord`, rolls the weekly quests (§11), and fires the prefetch without awaiting it —
    /// a slow generation call must never hold up B8.
    @MainActor
    static func finishSession(id: UUID, questionIds: [String], services: AppServices) async {
        let now = services.clock.now
        await services.repos.sessions.finish(id, completed: true, at: now, questionIds: questionIds)
        let newState = ProgressMath.refreshQuests(await services.repos.settings.questState(),
                                                  sessions: await services.repos.sessions.all(),
                                                  events: await services.repos.events.all(),
                                                  nuggets: await services.repos.nuggets.all(),
                                                  matters: await services.repos.matters.matters(),
                                                  settings: await services.repos.settings.settings(),
                                                  now: now, calendar: services.clock.calendar)
        await services.repos.settings.setQuestState(newState)
        Task { await Pipeline.prefetch(repos: services.repos, llm: services.ai, now: now) }
    }
}
