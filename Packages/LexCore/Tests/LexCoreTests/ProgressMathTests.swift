import Foundation
import Testing
@testable import LexCore

@Suite struct ProgressMathTests {
    // MARK: - Fixtures

    private let now = TestData.clock.now                // Monday 28 Sep 2026, 09:00 SGT
    private let calendar = TestData.clock.calendar

    private func weekStart(weeksAgo: Int) -> Date {
        calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: ProgressMath.weekStart(for: now, calendar: calendar))!
    }

    private func dateIn(weeksAgo: Int, dayOffset: Int, hour: Int = 9) -> Date {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart(weeksAgo: weeksAgo))!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    private func completedSession(endingAt date: Date) -> SessionRecord {
        SessionRecord(id: UUID(), mode: .daily, startedAt: date.addingTimeInterval(-600), endedAt: date,
                     activeMinutes: 10, questionIds: ["pdpa-01"], completed: true)
    }

    /// `days` distinct completed-session days in the week `weeksAgo` weeks before `now`.
    private func sessionsForWeek(weeksAgo: Int, days: Int) -> [SessionRecord] {
        (0..<days).map { completedSession(endingAt: dateIn(weeksAgo: weeksAgo, dayOffset: $0)) }
    }

    private let settings = AppSettings(weeklyTargetDays: 5)

    // MARK: - Weeks

    @Test func sundayNightAndMondayMorningFallInDifferentWeeks() {
        var c = DateComponents(year: 2026, month: 9, day: 27, hour: 23, minute: 30)
        c.timeZone = TimeZone(identifier: "Asia/Singapore")
        let sundayNight = calendar.date(from: c)!
        c.day = 28; c.hour = 0; c.minute = 10
        let mondayMorning = calendar.date(from: c)!
        #expect(ProgressMath.weekStart(for: sundayNight, calendar: calendar)
                != ProgressMath.weekStart(for: mondayMorning, calendar: calendar))
    }

    // MARK: - Streak

    @Test func threeConsecutiveHitWeeksGiveAStreakOfThree() {
        let sessions = (1...3).flatMap { sessionsForWeek(weeksAgo: $0, days: 5) }
        let quests = QuestState(weekStart: weekStart(weeksAgo: 0), quests: [])
        let summary = ProgressMath.streak(sessions: sessions, settings: settings, quests: quests, now: now, calendar: calendar)
        #expect(summary.weeks == 3)
        #expect(summary.target == 5)
    }

    @Test func aMissedWeekWithNoFreezeResetsTheStreakToZero() {
        // A hit week further back must not resurrect the streak once a bare week breaks it.
        let sessions = sessionsForWeek(weeksAgo: 2, days: 5)
        let quests = QuestState(weekStart: weekStart(weeksAgo: 0), quests: [])
        let summary = ProgressMath.streak(sessions: sessions, settings: settings, quests: quests, now: now, calendar: calendar)
        #expect(summary.weeks == 0)
    }

    @Test func aDealModeWeekIsPausedAndNeitherCountsNorBreaks() {
        let sessions = sessionsForWeek(weeksAgo: 2, days: 5)
        let quests = QuestState(weekStart: weekStart(weeksAgo: 0), quests: [], pausedWeeks: [weekStart(weeksAgo: 1)])
        let summary = ProgressMath.streak(sessions: sessions, settings: settings, quests: quests, now: now, calendar: calendar)
        #expect(summary.weeks == 1)                       // only the hit week (weeksAgo 2) counts
        #expect(summary.recentWeeks.contains(.paused))
    }

    // Q1c: DealModeView adds the *current* week to `pausedWeeks` as soon as deal mode starts (App §11). By
    // the time `refreshQuests` rolls that week over as `closingStart`, it must not add it a second time.
    @Test func refreshQuestsNeverDuplicatesAWeekAlreadyInPausedWeeks() {
        let dealModeSettings = AppSettings(weeklyTargetDays: 5, dealModeUntil: dateIn(weeksAgo: 0, dayOffset: 6))
        let staleState = QuestState(weekStart: weekStart(weeksAgo: 1), quests: [],
                                    pausedWeeks: [weekStart(weeksAgo: 1)])   // DealModeView already recorded it

        let rolled = ProgressMath.refreshQuests(staleState, sessions: [], events: [], nuggets: [], matters: [],
                                                settings: dealModeSettings, now: now, calendar: calendar)

        let matches = rolled.pausedWeeks.filter { calendar.isDate($0, inSameDayAs: weekStart(weeksAgo: 1)) }
        #expect(matches.count == 1)
    }

    @Test func aMissedWeekWithABankedFreezeSurvivesAndConsumesIt() {
        // weeksAgo 2 and 3 are hit; weeksAgo 1 has no sessions but a freeze is on hand to cover it.
        let sessions = (2...3).flatMap { sessionsForWeek(weeksAgo: $0, days: 5) }
        let staleState = QuestState(weekStart: weekStart(weeksAgo: 1), quests: [], freezesBanked: 1)

        let rolled = ProgressMath.refreshQuests(staleState, sessions: sessions, events: [], nuggets: [],
                                                matters: [], settings: settings, now: now, calendar: calendar)
        #expect(rolled.freezesBanked == 0)                 // consumed
        #expect(rolled.frozenWeeks.contains { calendar.isDate($0, inSameDayAs: weekStart(weeksAgo: 1)) })

        let summary = ProgressMath.streak(sessions: sessions, settings: settings, quests: rolled, now: now, calendar: calendar)
        #expect(summary.weeks == 3)                        // the frozen week keeps the streak alive
    }

    // MARK: - Weekly quests

    @Test func allThreeQuestsDoneBanksOneFreezeAndOnlyOnceAWeek() {
        let targetSettings = AppSettings(weeklyTargetDays: 3)
        let sessions = (0..<3).map { completedSession(endingAt: dateIn(weeksAgo: 0, dayOffset: $0)) }
        let matter = Matter(id: "m1", codename: "Falcon", lastDebriefAt: dateIn(weeksAgo: 0, dayOffset: 1), active: true)
        let nuggets = (0..<2).map {
            Nugget(id: "n\($0)", whatHappened: "x", whatWorked: "y", tags: NuggetTags(),
                  anonymisation: AnonymisationOptions(), createdAt: dateIn(weeksAgo: 0, dayOffset: $0))
        }

        let first = ProgressMath.refreshQuests(nil, sessions: sessions, events: [], nuggets: nuggets,
                                               matters: [matter], settings: targetSettings, now: now, calendar: calendar)
        #expect(first.quests.allSatisfy { $0.progress >= $0.target })
        #expect(first.freezesBanked == 1)

        let second = ProgressMath.refreshQuests(first, sessions: sessions, events: [], nuggets: nuggets,
                                                matters: [matter], settings: targetSettings, now: now, calendar: calendar)
        #expect(second.freezesBanked == 1)                 // not banked twice in the same week
    }

    // MARK: - Coverage

    @Test func reviewedNinetyOneDaysAgoDoesNotCountAsCovered() {
        let concepts = [
            Concept(id: "old", statement: "s", domain: "Data protection", topic: "t", status: .active),
            Concept(id: "recent", statement: "s", domain: "Data protection", topic: "t", status: .active),
        ]
        let events = [
            ReviewEvent(id: UUID(), questionId: "pdpa-01", sessionId: UUID(),
                       shownAt: now.addingTimeInterval(-91 * 86_400), answeredAt: now.addingTimeInterval(-91 * 86_400),
                       activeSeconds: 30, grader: .selfGraded, rubricHits: [0],
                       conceptRatings: ["old": .good], overridden: false, disputed: false),
            ReviewEvent(id: UUID(), questionId: "pdpa-02", sessionId: UUID(),
                       shownAt: now.addingTimeInterval(-90 * 86_400), answeredAt: now.addingTimeInterval(-90 * 86_400),
                       activeSeconds: 30, grader: .selfGraded, rubricHits: [0],
                       conceptRatings: ["recent": .good], overridden: false, disputed: false),
        ]
        let rows = ProgressMath.coverage(concepts: concepts, events: events, now: now)
        let row = try! #require(rows.first { $0.domain == "Data protection" })
        #expect(row.reviewed90d == 0.5)                    // "old" (91d) excluded, "recent" (90d) included
        #expect(row.neverTested == 0)
    }

    // MARK: - Path nodes

    @Test func pathNodeStatesFollowTheRetrievabilityThresholds() {
        let scheduler = FSRSScheduler()
        func state(id: String, elapsedDays: Int) -> ConceptState {
            ConceptState(conceptId: id, stability: 20, difficulty: 5,
                        due: now, reps: 3, lapses: 0,
                        lastReview: now.addingTimeInterval(-Double(elapsedDays) * 86_400), phase: .review)
        }
        let fresh = state(id: "fresh", elapsedDays: 9)      // R ≈ 0.95
        let fading = state(id: "fading", elapsedDays: 48)   // R ≈ 0.80
        let rusty = state(id: "rusty", elapsedDays: 256)    // R ≈ 0.50
        #expect(scheduler.retrievability(fresh, at: now)! >= 0.9)
        #expect((0.7..<0.9).contains(scheduler.retrievability(fading, at: now)!))
        #expect(scheduler.retrievability(rusty, at: now)! < 0.7)

        let concepts = [
            Concept(id: "fresh", statement: "s", domain: "Data protection", topic: "Fresh topic", status: .active),
            Concept(id: "fading", statement: "s", domain: "Data protection", topic: "Fading topic", status: .active),
            Concept(id: "rusty", statement: "s", domain: "Data protection", topic: "Rusty topic", status: .active),
        ]
        let states = ["fresh": fresh, "fading": fading, "rusty": rusty]

        let nodes = ProgressMath.pathNodes(domain: "Data protection", concepts: concepts, states: states, now: now)
        #expect(nodes.first { $0.topic == "Fresh topic" }?.state == .fresh)
        #expect(nodes.first { $0.topic == "Fading topic" }?.state == .fading)
        #expect(nodes.first { $0.topic == "Rusty topic" }?.state == .rusty)
        #expect(nodes.first { $0.topic == "Rusty topic" }?.isCurrent == true)   // REFRESH goes to the lowest-R node
    }

    @Test func aStaleConceptPausesItsNode() {
        let concepts = [Concept(id: "c1", statement: "s", domain: "Data protection", topic: "T", status: .stale)]
        let nodes = ProgressMath.pathNodes(domain: "Data protection", concepts: concepts, states: [:], now: now)
        #expect(nodes.first?.state == .paused)
    }

    // MARK: - Confidently wrong

    @Test func confidentlyWrongKeepsOnlySureAndMissedAnswers() {
        let questions = TestData.seedQuestions()
        let q = questions[0]
        let sureAndMissed = ReviewEvent(id: UUID(), questionId: q.id, sessionId: UUID(), shownAt: now, answeredAt: now,
                                        activeSeconds: 30, confidence: .sure, grader: .selfGraded, rubricHits: [],
                                        conceptRatings: [q.id: .again], overridden: false, disputed: false)
        let sureAndRight = ReviewEvent(id: UUID(), questionId: questions[1].id, sessionId: UUID(), shownAt: now, answeredAt: now,
                                       activeSeconds: 30, confidence: .sure, grader: .selfGraded, rubricHits: [0, 1],
                                       conceptRatings: [questions[1].id: .good], overridden: false, disputed: false)
        let guessedAndMissed = ReviewEvent(id: UUID(), questionId: questions[2].id, sessionId: UUID(), shownAt: now, answeredAt: now,
                                           activeSeconds: 30, confidence: .guessing, grader: .selfGraded, rubricHits: [],
                                           conceptRatings: [questions[2].id: .again], overridden: false, disputed: false)
        let result = ProgressMath.confidentlyWrong(events: [sureAndMissed, sureAndRight, guessedAndMissed], questions: questions)
        #expect(result.map(\.id) == [q.id])
    }

    // W1FIX #7: §10's definition (sure + again), not "no rubric hits"; duplicate question ids don't crash.
    @Test func confidentlyWrongUsesSureAndAgainAndToleratesDuplicateIds() {
        let questions = TestData.seedQuestions()
        let q = questions[0]
        // Partial hits but rated again while sure → confidently wrong (the old rubricHits.isEmpty rule missed it).
        let partial = ReviewEvent(id: UUID(), questionId: q.id, sessionId: UUID(), shownAt: now, answeredAt: now,
                                  activeSeconds: 30, confidence: .sure, grader: .ai, rubricHits: [0],
                                  conceptRatings: [q.id: .again], overridden: false, disputed: false)
        // No hits but rated hard → not confidently wrong.
        let hard = ReviewEvent(id: UUID(), questionId: questions[1].id, sessionId: UUID(), shownAt: now, answeredAt: now,
                               activeSeconds: 30, confidence: .sure, grader: .ai, rubricHits: [],
                               conceptRatings: [questions[1].id: .hard], overridden: false, disputed: false)
        let result = ProgressMath.confidentlyWrong(events: [partial, hard], questions: questions + [q])
        #expect(result.map(\.id) == [q.id])
    }

    // MARK: - Rhythm

    @Test func rhythmCountsSessionsPerDayCappedAtTwo() {
        let day0 = dateIn(weeksAgo: 0, dayOffset: 0)
        let sessions = [completedSession(endingAt: day0),
                        completedSession(endingAt: day0.addingTimeInterval(3_600)),
                        completedSession(endingAt: day0.addingTimeInterval(7_200))]
        let grid = ProgressMath.rhythm(sessions: sessions, weeks: 1, now: now, calendar: calendar)
        #expect(grid.count == 1)
        #expect(grid[0][0] == 2)                            // 3 sessions capped at 2
        #expect(grid[0][1] == 0)
    }
}
