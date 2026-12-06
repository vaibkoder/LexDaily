import Foundation
import Testing
@testable import LexCore

@Suite struct ContractTests {
    /// Expected values produced by scripts/check_questions.py `norm()`.
    @Test(arguments: [
        ("To the  Ex-Parte, 2014!", "totheexparte2014"),
        ("s 26D(1) PDPA \u{2014} \u{201C}reasonable\u{201D} purposes", "s26d1pdpareasonablepurposes"),
        ("\u{0130}stanbul CAF\u{00C9} Stra\u{00DF}e \u{FB01}le", "istanbulcafstraele"),
        ("OCR tothe\nnext\tpage-\nbreak", "ocrtothenextpagebreak"),
        ("KELVIN \u{212A} \u{00BD} \u{FF12}\u{FF10}\u{FF12}\u{FF16} reg.10(1)(b)", "kelvinkreg101b"),
    ])
    func normaliseMatchesPython(input: String, expected: String) {
        #expect(GroundingWall.normalise(input) == expected)
    }

    @Test func containsIgnoresCaseSpacingAndPunctuation() {
        let text = "…must take appropriate steps to ascertain whether, and to ensure that, the recipient…"
        #expect(GroundingWall.contains(anchor: "Take appropriate steps to ascertain whether and", in: text))
        #expect(GroundingWall.contains(anchor: "tothe recipient", in: "ensure that, to the recipient"))
        #expect(!GroundingWall.contains(anchor: "take reasonable steps", in: text))
        #expect(!GroundingWall.contains(anchor: "— ,", in: text))
    }

    @Test func retrievabilityIsNilForAFreshState() {
        let f = FSRSScheduler()
        let s = f.newState(conceptId: "pdpa-01", now: TestData.clock.now)
        #expect(s.phase == .new)
        #expect(f.retrievability(s, at: TestData.clock.now) == nil)
    }

    @Test func retrievabilityFollowsTheFSRSCurve() throws {
        let now = TestData.clock.now
        let s = ConceptState(conceptId: "c", stability: 10, difficulty: 5, due: now, reps: 1, lapses: 0,
                             lastReview: now, phase: .review)
        let f = FSRSScheduler()
        #expect(f.retrievability(s, at: now) == 1)
        // At t = S days, FSRS-5 R = 0.9 by construction.
        let r = try #require(f.retrievability(s, at: now.addingTimeInterval(10 * 86_400)))
        #expect(abs(r - 0.9) < 1e-9)
        let later = try #require(f.retrievability(s, at: now.addingTimeInterval(40 * 86_400)))
        #expect(later < r)
    }

    @Test func fixedClockIsMondayNineInSingapore() {
        let c = TestData.clock.calendar
        #expect(c.timeZone.identifier == "Asia/Singapore")
        #expect(c.firstWeekday == 2)
        #expect(c.component(.weekday, from: TestData.clock.now) == 2)
        #expect(c.component(.hour, from: TestData.clock.now) == 9)
    }

    @Test func badQuestionHasTheDefectsC3MustCatch() {
        let q = TestData.badQuestion
        #expect(q.rubric.count == 2)
        #expect(q.citations[0].anchor.wordCount == 5)
    }

    @Test func jsonCodingDatesAndOrigins() throws {
        struct Box: Codable, Equatable { var at: Date; var origin: QuestionOrigin; var conceptIds: [String] }
        let at = Date(timeIntervalSince1970: 1_790_000_000.125)
        let box = Box(at: at, origin: .generated(model: "claude-sonnet-5", promptVersion: "gen-1"), conceptIds: ["x"])
        let data = try JSONCoding.encoder.encode(box)
        let json = String(decoding: data, as: UTF8.self)
        #expect(json.contains(#""concept_ids""#))
        #expect(json.contains(#""prompt_version":"gen-1""#))
        #expect(json.contains(".125Z"))
        #expect(try JSONCoding.decoder.decode(Box.self, from: data) == box)
        for o in [QuestionOrigin.seed, .nugget(nuggetId: "n1")] {
            let d = try JSONCoding.encoder.encode(o)
            #expect(try JSONCoding.decoder.decode(QuestionOrigin.self, from: d) == o)
        }
        let dateOnly = try JSONCoding.decoder.decode([Date].self, from: Data(#"["2014-06-01","2026-09-24T01:02:03Z"]"#.utf8))
        #expect(Calendar.utc.dateComponents([.year, .month, .day, .hour], from: dateOnly[0])
                == DateComponents(year: 2014, month: 6, day: 1, hour: 0))
        #expect(dateOnly[1].timeIntervalSince1970 == 1_790_211_723)
    }

    @Test func eventRoundTripKeepsConceptRatingKeys() throws {
        let e = ReviewEvent(id: UUID(), questionId: "pdpa-01", sessionId: UUID(), shownAt: TestData.clock.now,
                            answeredAt: TestData.clock.now, activeSeconds: 30, confidence: .thinkSo,
                            grader: .selfGraded, rubricHits: [0, 2], conceptRatings: ["pdpa-01": .good, "ip-18": .again],
                            overridden: false, disputed: false)
        let back = try JSONCoding.decoder.decode(ReviewEvent.self, from: JSONCoding.encoder.encode(e))
        #expect(back == e)
    }

    @Test func redactedTextHasNoPublicInitButRoundTrips() throws {
        let r = Redactor.redact("Project Falcon", aliases: [], extraTerms: [], keepOriginal: []).redacted
        #expect(r.value == "Project Falcon")
        let turn = DebriefTurn(role: .user, text: r, at: TestData.clock.now)
        #expect(try JSONCoding.decoder.decode(DebriefTurn.self, from: JSONCoding.encoder.encode(turn)) == turn)
    }

    @Test func settingsDefaults() {
        let s = AppSettings()
        #expect(s.areas == Taxonomy.defaultAreaKeys)
        #expect(s.weeklyTargetDays == 5 && s.reminderHour == 8 && s.reminderMinute == 15)
        #expect(s.weeklyDebrief == DebriefCadence(weekday: 6, hour: 17, minute: 30))
        #expect(!s.onboarded && !s.includeInICloudBackup && s.jurisdiction == "SG")
    }

    @Test func wordAndSentenceCounts() {
        #expect("  one two\nthree\tfour ".wordCount == 4)
        #expect("".wordCount == 0)
        #expect("First point. Second point? Third!".sentenceCount == 3)
    }

    @Test func offlineLLMAlwaysThrowsOffline() async {
        let req = LLMRequest(system: "s", user: .trusted("u"), output: OutputSchema(name: "o", schema: .object([:])),
                             maxTokens: 1, promptVersion: "t")
        await #expect(throws: AIError.offline) { try await OfflineLLM().run(req) }
        let keys = InMemoryKeyStore(nil)
        #expect(keys.apiKey() == nil)
        try? keys.setAPIKey("demo-key")
        #expect(keys.apiKey() == "demo-key")
    }
}
