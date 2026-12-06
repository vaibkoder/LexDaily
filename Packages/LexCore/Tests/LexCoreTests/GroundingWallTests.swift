import Foundation
import Testing
@testable import LexCore

@Suite struct GroundingWallTests {
    /// A minimal, otherwise-valid question so a single rule can be tested in isolation.
    private static func validQuestion(anchor: String = "the quick brown fox jumps over lazy dog today",
                                      locator: String = "s 1", source: String = "src1") -> Question {
        let citation = Citation(id: "c1", source: source, locator: locator, anchor: anchor)
        let rubric = [
            RubricPoint(point: "First point", cites: ["c1"]),
            RubricPoint(point: "Second point", cites: ["c1"]),
            RubricPoint(point: "Third point", cites: ["c1"]),
        ]
        return Question(id: "t1", domain: "Test", topic: "Topic", category: .hypothetical, format: .issueSpot,
                        practiceContext: "ctx", prompt: "A short hypothetical fact pattern for testing purposes only.",
                        modelAnswer: "A short model answer citing the rule.", rubric: rubric, citations: [citation],
                        timeSec: 120, difficulty: 1, currency: Currency(status: .current, note: ""),
                        whyItMatters: "It matters for testing.")
    }

    @Test func seedsPassTheSwiftWall() {
        let qs = TestData.seedQuestions()
        #expect(qs.count == 31)
        for q in qs {
            #expect(GroundingWall.schemaErrors(q).isEmpty, "\(q.id): \(GroundingWall.schemaErrors(q))")
        }
    }

    @Test func badQuestionFailsTheWall() {
        #expect(!GroundingWall.schemaErrors(TestData.badQuestion).isEmpty)
    }

    @Test func fiveWordAnchorFails() {
        let q = Self.validQuestion(anchor: "only five words here now")
        #expect(q.citations[0].anchor.wordCount == 5)
        let errs = GroundingWall.schemaErrors(q)
        #expect(errs.contains { $0.contains("6–15 words") })
    }

    @Test func shortAnchorFailsOnNormalisedLength() {
        // 6 words but under 20 normalised characters once punctuation/spaces are stripped.
        let q = Self.validQuestion(anchor: "a b c d e f")
        let errs = GroundingWall.schemaErrors(q)
        #expect(errs.contains { $0.contains("too short to be distinctive") })
    }

    @Test func rubricCountOutOfRangeFails() {
        var q = Self.validQuestion()
        q.rubric = Array(q.rubric.prefix(2))
        #expect(GroundingWall.schemaErrors(q).contains { $0.contains("3–5 points") })
    }

    @Test func pagedAnchorOnNextPagePasses() {
        let q = Self.validQuestion(locator: "p 5", source: "src1")
        let source = Source(id: "src1", title: "T", shortName: "T", type: .textbook,
                            asAt: TestData.clock.now, addedAt: TestData.clock.now, isSeed: true)
        let p5 = Passage(id: "src1#p5", sourceId: "src1", locator: "p 5", text: "irrelevant filler text only")
        let p6 = Passage(id: "src1#p6", sourceId: "src1", locator: "p 6",
                         text: "before the quick brown fox jumps over lazy dog today after")
        #expect(GroundingWall.check(q, sources: ["src1": source], passages: [p5, p6]).isEmpty)
    }

    @Test func pagedAnchorTwoPagesLaterFails() {
        let q = Self.validQuestion(locator: "p 5", source: "src1")
        let source = Source(id: "src1", title: "T", shortName: "T", type: .textbook,
                            asAt: TestData.clock.now, addedAt: TestData.clock.now, isSeed: true)
        let p5 = Passage(id: "src1#p5", sourceId: "src1", locator: "p 5", text: "irrelevant filler text only")
        let p7 = Passage(id: "src1#p7", sourceId: "src1", locator: "p 7",
                         text: "before the quick brown fox jumps over lazy dog today after")
        let errs = GroundingWall.check(q, sources: ["src1": source], passages: [p5, p7])
        #expect(!errs.isEmpty)
        #expect(errs.contains { $0.contains("anchor not on p 5") })
    }

    @Test func nonPagedAnchorAnywhereInSourcePasses() {
        let q = Self.validQuestion(locator: "s 26D(1)", source: "src1")
        let source = Source(id: "src1", title: "T", shortName: "T", type: .statute,
                            asAt: TestData.clock.now, addedAt: TestData.clock.now, isSeed: true)
        let passage = Passage(id: "src1#s1", sourceId: "src1", locator: "s 1",
                              text: "before the quick brown fox jumps over lazy dog today after")
        #expect(GroundingWall.check(q, sources: ["src1": source], passages: [passage]).isEmpty)
    }

    // W1FIX #8 (mirrors check_questions.py): "paged" is a property of the source, not the locator.
    @Test func pagedSourceRejectsANonPageLocator() {
        let q = Self.validQuestion(locator: "s 1", source: "src1")
        let source = Source(id: "src1", title: "T", shortName: "T", type: .textbook,
                            asAt: TestData.clock.now, addedAt: TestData.clock.now, isSeed: true)
        let p5 = Passage(id: "src1#p5", sourceId: "src1", locator: "p 5",
                         text: "before the quick brown fox jumps over lazy dog today after")
        let errs = GroundingWall.check(q, sources: ["src1": source], passages: [p5])
        #expect(errs.contains { $0.contains("locator must be 'p NNN'") })
    }

    @Test func nonPagedSourceSearchesEverywhereEvenForAPageLikeLocator() {
        let q = Self.validQuestion(locator: "p 5", source: "src1")
        let source = Source(id: "src1", title: "T", shortName: "T", type: .statute,
                            asAt: TestData.clock.now, addedAt: TestData.clock.now, isSeed: true)
        let passage = Passage(id: "src1#s9", sourceId: "src1", locator: "s 9",
                              text: "before the quick brown fox jumps over lazy dog today after")
        #expect(GroundingWall.check(q, sources: ["src1": source], passages: [passage]).isEmpty)
    }

    @Test func unknownSourceFails() {
        let q = Self.validQuestion(locator: "s 26D(1)", source: "does-not-exist")
        #expect(GroundingWall.check(q, sources: [:], passages: []).contains { $0.contains("unknown source") })
    }
}
