import Foundation
import Testing
@testable import LexCore

@Suite struct FSRSSchedulerTests {
    // Acceptance 1: New → good → due in the future, and R at due ≈ 0.9 (±0.05).
    @Test func newConceptRatedGoodIsDueInTheFutureAtAboutNinetyPercentRetrievability() {
        let f = FSRSScheduler()
        let now = TestData.clock.now
        let fresh = f.newState(conceptId: "pdpa-01", now: now)
        let reviewed = f.apply(.good, to: fresh, at: now)

        #expect(reviewed.due > now)
        #expect(reviewed.phase != .new)
        #expect(reviewed.reps == 1)

        let r = f.retrievability(reviewed, at: reviewed.due)
        let retrievability = try! #require(r)
        #expect(abs(retrievability - 0.9) < 0.05)
    }

    @Test func applyIncrementsLapsesOnlyOnAgain() {
        let f = FSRSScheduler()
        let now = TestData.clock.now
        let fresh = f.newState(conceptId: "c", now: now)
        let afterGood = f.apply(.good, to: fresh, at: now)
        #expect(afterGood.lapses == 0)
        let afterAgain = f.apply(.again, to: afterGood, at: afterGood.due)
        #expect(afterAgain.lapses == 1)
        #expect(afterAgain.reps == 2)
    }
}

@Suite struct RatingMapperTests {
    // Acceptance 2: the mapper table (6 rows, including the clinic cap and MCQ).
    @Test(arguments: [
        // (label, format, rubricTotal, hits, confidence, expected)
        ("free text, full marks + sure → easy", QuestionFormat.issueSpot, 4, 4, Confidence.sure, ReviewRating.easy),
        ("free text, full marks but not sure → good", QuestionFormat.issueSpot, 4, 4, Confidence.thinkSo, ReviewRating.good),
        ("free text, 0.6 ratio → hard", QuestionFormat.rule, 5, 3, Confidence.guessing, ReviewRating.hard),
        ("free text, 0.2 ratio → again", QuestionFormat.rule, 5, 1, Confidence.guessing, ReviewRating.again),
        ("clause-clinic caps at good even at full marks + sure", QuestionFormat.clauseClinic, 4, 4, Confidence.sure, ReviewRating.good),
        ("explain-it caps at good even at full marks + sure", QuestionFormat.explainIt, 3, 3, Confidence.sure, ReviewRating.good),
    ])
    func freeTextTable(label: String, format: QuestionFormat, rubricTotal: Int, hits: Int,
                       confidence: Confidence, expected: ReviewRating) {
        let q = makeQuestion(id: "q1", format: format, rubricTotal: rubricTotal, timeSec: 120)
        let outcome = ItemOutcome(confidence: confidence, grader: .selfGraded, rubricHits: Array(0..<hits), activeSeconds: 30)
        let ratings = RatingMapper.conceptRatings(question: q, outcome: outcome)
        #expect(ratings["q1"] == expected, Comment(rawValue: label))
    }

    @Test func mcqGradesOnCorrectnessAloneNotTheRubric() {
        let q = makeQuestion(id: "d1", format: .distinguish, rubricTotal: 3, timeSec: 75, mcqAnswerIndex: 2)

        let correctSure = ItemOutcome(confidence: .sure, grader: .auto, rubricHits: [], mcqCorrect: true, activeSeconds: 20)
        #expect(RatingMapper.conceptRatings(question: q, outcome: correctSure)["d1"] == .easy)

        let correctNotSure = ItemOutcome(confidence: .thinkSo, grader: .auto, rubricHits: [], mcqCorrect: true, activeSeconds: 20)
        #expect(RatingMapper.conceptRatings(question: q, outcome: correctNotSure)["d1"] == .good)

        let wrong = ItemOutcome(confidence: .sure, grader: .auto, rubricHits: [], mcqCorrect: false, activeSeconds: 20)
        #expect(RatingMapper.conceptRatings(question: q, outcome: wrong)["d1"] == .again)
    }

    @Test func rubricPointsWithConceptsRateEachConceptSeparately() {
        // Point 0 hits concept A only; point 1 hits concept B only; point 2 (no `concepts`) counts for both.
        let q = Question(id: "multi", domain: "Data protection", topic: "t", category: .hypothetical, format: .issueSpot,
                         practiceContext: "ctx", prompt: "p",
                         modelAnswer: "a",
                         rubric: [
                            RubricPoint(point: "a-only", cites: [], concepts: ["A"]),
                            RubricPoint(point: "b-only", cites: [], concepts: ["B"]),
                            RubricPoint(point: "shared", cites: []),
                         ],
                         citations: [], timeSec: 200, difficulty: 2,
                         currency: Currency(status: .current, note: ""), whyItMatters: "w",
                         conceptIds: ["A", "B"])
        // Hit points 0 and 2: A's relevant points are {0,2} (both hit) → 1.0. B's relevant points are
        // {1,2} (only 2 hit) → 0.5, which lands in the "hard" band (< 0.8, not < 0.5).
        let outcome = ItemOutcome(confidence: .sure, grader: .ai, rubricHits: [0, 2], activeSeconds: 60)
        let ratings = RatingMapper.conceptRatings(question: q, outcome: outcome)
        #expect(ratings["A"] == .easy)   // 1.0 + sure
        #expect(ratings["B"] == .hard)   // 0.5
    }

    @Test func confidentlyWrongIsSureAndAgain() {
        #expect(RatingMapper.isConfidentlyWrong(confidence: .sure, rating: .again))
        #expect(!RatingMapper.isConfidentlyWrong(confidence: .thinkSo, rating: .again))
        #expect(!RatingMapper.isConfidentlyWrong(confidence: .sure, rating: .good))
    }
}

@Suite struct SessionPlannerTests {
    let calendar = TestData.clock.calendar
    let now = TestData.clock.now

    private func seedConcepts(_ questions: [Question]) -> [Concept] {
        questions.map { q in
            Concept(id: q.id, statement: q.topic, domain: q.domain, topic: q.topic, status: .active)
        }
    }

    // Acceptance 3: 50 seeds, all new, all areas on.
    @Test func dailySessionFromAllNewSeeds() {
        let questions = TestData.seedQuestions()
        let concepts = seedConcepts(questions)
        let items = SessionPlanner.plan(now: now, mode: .daily, settings: AppSettings(), concepts: concepts,
                                        states: [:], questions: questions, history: [], calendar: calendar)

        let warmUps = items.filter { $0.block == .warmUp }
        #expect(warmUps.count >= 2)
        #expect(items.filter { $0.block == .scenario }.count == 1)
        #expect(items.filter { $0.block == .clinic }.count == 1)
        #expect(items.filter { $0.block == .explain }.count == 1)

        let totalTime = items.reduce(0) { $0 + $1.question.timeSec }
        #expect(totalTime <= 900)

        // No two consecutive warm-ups share a domain, where avoidable. Aggressive budget trimming can
        // legitimately leave every surviving warm-up in one domain (only the shortest candidates make
        // the cut, and here they cluster in "Intellectual property") — interleaving genuinely can't help
        // when one domain outnumbers the rest, so the rule only binds when a full interleave is possible.
        // `domainInterleaveSeparatesTwoDomains` below isolates the interleave itself from that effect.
        let largestDomain = Dictionary(grouping: warmUps, by: \.question.domain).values.map(\.count).max() ?? 0
        if largestDomain <= (warmUps.count + 1) / 2 {
            for i in 1..<warmUps.count {
                #expect(warmUps[i].question.domain != warmUps[i - 1].question.domain)
            }
        }
    }

    // Acceptance 3 (domain interleave, isolated from the budget trim's tendency to leave only the
    // shortest domain's candidates behind): warm-ups from two domains, comfortably inside budget, come
    // out with no two consecutive items sharing a domain.
    @Test func domainInterleaveSeparatesTwoDomains() {
        let questions = [
            makeQuestion(id: "a1", domain: "Data protection", format: .rule, rubricTotal: 3, timeSec: 60),
            makeQuestion(id: "a2", domain: "Data protection", format: .rule, rubricTotal: 3, timeSec: 60),
            makeQuestion(id: "b1", domain: "Intellectual property", format: .rule, rubricTotal: 3, timeSec: 60),
            makeQuestion(id: "b2", domain: "Intellectual property", format: .rule, rubricTotal: 3, timeSec: 60),
        ]
        let concepts = seedConcepts(questions)
        let items = SessionPlanner.plan(now: now, mode: .daily, settings: AppSettings(), concepts: concepts,
                                        states: [:], questions: questions, history: [], calendar: calendar)
        for i in 1..<items.count {
            #expect(items[i].question.domain != items[i - 1].question.domain)
        }
    }

    // Acceptance 3 (shortest-candidate rule, isolated from the coverage-probe forcing exactly one
    // concept in regardless of timeSec — see dailySessionFromAllNewSeeds): within a single priority
    // tier, the shortest eligible candidate for each slot wins.
    @Test func shortestCandidateWinsWithinATier() {
        let questions = [
            makeQuestion(id: "long-scenario", domain: "Data protection", format: .issueSpot, rubricTotal: 4, timeSec: 240),
            makeQuestion(id: "short-scenario", domain: "Intellectual property", format: .issueSpot, rubricTotal: 4, timeSec: 120),
            makeQuestion(id: "long-clinic", domain: "Data protection", format: .clauseClinic, rubricTotal: 4, timeSec: 240),
            makeQuestion(id: "short-clinic", domain: "Intellectual property", format: .clauseClinic, rubricTotal: 4, timeSec: 150),
        ]
        // All four concepts are equally overdue (same tier), so only timeSec should decide the pick.
        let due = now.addingTimeInterval(-86_400)
        let states = Dictionary(uniqueKeysWithValues: questions.map {
            ($0.id, ConceptState(conceptId: $0.id, stability: 5, difficulty: 5, due: due, reps: 1, lapses: 0,
                                 lastReview: now.addingTimeInterval(-5 * 86_400), phase: .review))
        })
        let concepts = seedConcepts(questions)

        let items = SessionPlanner.plan(now: now, mode: .daily, settings: AppSettings(), concepts: concepts,
                                        states: states, questions: questions, history: [], calendar: calendar)

        #expect(items.first { $0.block == .scenario }?.id == "short-scenario")
        #expect(items.first { $0.block == .clinic }?.id == "short-clinic")
    }

    // Acceptance 4: maintenance — warm-up only, ≤ 300 s.
    @Test func maintenanceSessionIsWarmUpOnlyWithinBudget() {
        let questions = TestData.seedQuestions()
        let concepts = seedConcepts(questions)
        let items = SessionPlanner.plan(now: now, mode: .maintenance, settings: AppSettings(), concepts: concepts,
                                        states: [:], questions: questions, history: [], calendar: calendar)

        #expect(!items.isEmpty)
        #expect(items.allSatisfy { $0.block == .warmUp })
        let totalTime = items.reduce(0) { $0 + $1.question.timeSec }
        #expect(totalTime <= 300)
    }

    // Acceptance 5: sprint on data-protection — only that domain.
    @Test func sprintRestrictsToItsDomain() {
        let questions = TestData.seedQuestions()
        let concepts = seedConcepts(questions)
        var settings = AppSettings()
        settings.sprint = Sprint(domain: "data-protection", until: now.addingTimeInterval(7 * 86_400), label: "PDPA sprint")
        let items = SessionPlanner.plan(now: now, mode: .sprint, settings: settings, concepts: concepts,
                                        states: [:], questions: questions, history: [], calendar: calendar)

        #expect(!items.isEmpty)
        #expect(items.allSatisfy { $0.question.domain == "Data protection" })
        let totalTime = items.reduce(0) { $0 + $1.question.timeSec }
        #expect(totalTime <= 1_200)
    }

    // Acceptance 6: a warm-up confusable pair, with one forced in as overdue → the other within 2.
    @Test func confusablePartnerIsPulledInAndPlacedNearby() {
        // pdpa-20 (framework) is linked to pdpa-16 (rule) here: both are warm-ups (§10 confusable pair).
        let questions = TestData.seedQuestions().map { q -> Question in
            var q = q
            if q.id == "pdpa-20" { q.confusableWith = "pdpa-16" }
            if q.id == "pdpa-16" { q.confusableWith = "pdpa-20" }
            return q
        }
        let concepts = seedConcepts(questions)
        var states: [String: ConceptState] = [:]
        states["pdpa-16"] = ConceptState(conceptId: "pdpa-16", stability: 5, difficulty: 5,
                                         due: now.addingTimeInterval(-3 * 86_400), reps: 2, lapses: 0,
                                         lastReview: now.addingTimeInterval(-10 * 86_400), phase: .review)

        let items = SessionPlanner.plan(now: now, mode: .daily, settings: AppSettings(), concepts: concepts,
                                        states: states, questions: questions, history: [], calendar: calendar)

        let ids = items.map(\.id)
        let i = try! #require(ids.firstIndex(of: "pdpa-16"))
        let j = try! #require(ids.firstIndex(of: "pdpa-20"))
        #expect(abs(i - j) <= 2)
    }

    // Acceptance 7: a concept rated sure + again yesterday → included, and first within its block.
    @Test func confidentlyWrongYesterdayIsIncludedAndFirst() {
        let questions = TestData.seedQuestions()
        let concepts = seedConcepts(questions)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        let event = ReviewEvent(id: UUID(), questionId: "pdpa-14", sessionId: UUID(),
                                shownAt: yesterday, answeredAt: yesterday, activeSeconds: 60,
                                confidence: .sure, response: "…", grader: .selfGraded, rubricHits: [],
                                conceptRatings: ["pdpa-14": .again], overridden: false, disputed: false)

        let items = SessionPlanner.plan(now: now, mode: .daily, settings: AppSettings(), concepts: concepts,
                                        states: [:], questions: questions, history: [event], calendar: calendar)

        #expect(items.first?.id == "pdpa-14")
        #expect(items.first?.probe == .confidentlyWrong)
    }

    // Acceptance 8: a nugget concept (domain "Practice", areaKey nil) is eligible with no area match.
    @Test func nuggetConceptIsAlwaysEligible() {
        // Only "ip" is on, and the nugget is the sole issue-spot candidate, so its inclusion can only be
        // explained by the nil-domain exemption (its "Practice" domain matches no area in `settings.areas`).
        let ipQuestions = TestData.seedQuestions().filter { $0.domain == "Intellectual property" && $0.format != .issueSpot }
        let nugget = makeQuestion(id: "nugget-1", domain: "Practice", format: .issueSpot, rubricTotal: 3, timeSec: 90)
        let questions = ipQuestions + [nugget]
        var concepts = seedConcepts(ipQuestions)
        concepts.append(Concept(id: "nugget-1", statement: "a nugget", domain: "Practice", topic: "practice notes", status: .active))

        var settings = AppSettings()
        settings.areas = ["ip"]   // "Practice" has no area key, so it must stay eligible regardless.

        let items = SessionPlanner.plan(now: now, mode: .daily, settings: settings, concepts: concepts,
                                        states: [:], questions: questions, history: [], calendar: calendar)
        #expect(items.contains { $0.id == "nugget-1" })
    }
}

@Suite struct SessionPlannerDemoTests {
    // W1FIX #3: on demo data, the daily plan fits 900 s and serves both of yesterday's
    // confidently-wrong items (pdpa-04, pdpa-06).
    @Test func dailyPlanOnDemoDataFitsBudgetAndServesConfidentlyWrong() async {
        let r = TestData.repositories()
        let now = TestData.clock.now
        await DemoData.seedAll(into: r, now: now)
        let items = SessionPlanner.plan(now: now, mode: .daily, settings: await r.settings.settings(),
                                        concepts: await r.concepts.all(), states: await r.concepts.states(),
                                        questions: await r.questions.active(), history: await r.events.all(),
                                        calendar: TestData.clock.calendar)
        let total = items.reduce(0) { $0 + $1.question.timeSec }
        #expect(total <= 900, "total \(total)")
        let ids = items.map(\.id)
        #expect(ids.contains("pdpa-04"))
        #expect(ids.contains("pdpa-06"))
        #expect(items.filter { $0.block == .warmUp }.count >= 2)
        // Both are issue-spots: the extra one rides in the scenario block, confidently-wrong first.
        let scenario = items.filter { $0.block == .scenario }
        #expect(scenario.allSatisfy { $0.probe == .confidentlyWrong })
    }

    // W1FIX #3(b): at most 3 confidently-wrong items are served; the 4th rolls over. Budget still holds.
    @Test func confidentlyWrongIsCappedAtThreeAndStaysInBudget() {
        let now = TestData.clock.now
        let calendar = TestData.clock.calendar
        let questions = TestData.seedQuestions()
        let concepts = questions.map { Concept(id: $0.id, statement: $0.topic, domain: $0.domain, topic: $0.topic, status: .active) }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        let history = ["pdpa-14", "pdpa-15", "pdpa-16", "pdpa-23"].map { id in
            ReviewEvent(id: UUID(), questionId: id, sessionId: UUID(), shownAt: yesterday, answeredAt: yesterday,
                        activeSeconds: 60, confidence: .sure, response: nil, grader: .selfGraded, rubricHits: [],
                        conceptRatings: [id: .again], overridden: false, disputed: false)
        }
        let items = SessionPlanner.plan(now: now, mode: .daily, settings: AppSettings(), concepts: concepts,
                                        states: [:], questions: questions, history: history, calendar: calendar)
        #expect(items.filter { $0.probe == .confidentlyWrong }.count == 3)
        #expect(items.reduce(0) { $0 + $1.question.timeSec } <= 900)
        #expect(items.filter { $0.block == .warmUp }.count >= 2)
    }
}

// MARK: - Test helpers

private func makeQuestion(id: String, domain: String = "Data protection", format: QuestionFormat,
                          rubricTotal: Int, timeSec: Int, mcqAnswerIndex: Int? = nil,
                          confusableWith: String? = nil, conceptIds: [String]? = nil,
                          currencyStatus: CurrencyStatus = .current) -> Question {
    Question(id: id, domain: domain, topic: "topic", category: mcqAnswerIndex == nil ? .hypothetical : .operative,
             format: format, practiceContext: "ctx", prompt: "prompt",
             options: mcqAnswerIndex.map { _ in ["a", "b", "c", "d"] }, answerIndex: mcqAnswerIndex,
             modelAnswer: "answer",
             rubric: (0..<rubricTotal).map { RubricPoint(point: "point \($0)", cites: []) },
             citations: [], confusableWith: confusableWith, timeSec: timeSec, difficulty: 1,
             currency: Currency(status: currencyStatus, note: ""), whyItMatters: "matters",
             conceptIds: conceptIds)
}
