import Foundation
import Testing
@testable import LexCore

@Suite struct AITaskTests {
    // MARK: Grader

    @Test func graderDropsAHitWhoseEvidenceIsNotInTheAnswer() async throws {
        let q = TestData.seedQuestions()[0]
        let answer = "The transfer needs a comparable standard of protection, so check the recipient's contract."
        let longFeedback = Array(repeating: "word", count: 80).joined(separator: " ")
        let llm = AIScriptedLLM { _ in
            AIPrompt.encode(AIPrompt.Grade.Output(points: [
                .init(index: 0, hit: true, evidence: "comparable standard of PROTECTION"),
                .init(index: 1, hit: true, evidence: "a binding corporate rule was signed"),
                .init(index: 2, hit: false, evidence: "check the recipient's contract"),
                .init(index: 9, hit: true, evidence: "The transfer needs"),
            ], feedback: longFeedback))
        }
        let r = try await AnswerGrader.grade(question: q, answer: .trusted(answer), llm: llm)
        #expect(r.hits == [0])
        #expect(r.evidence == [0: "comparable standard of PROTECTION"])
        #expect(r.feedback.wordCount == 60)
    }

    @Test func graderKeepsOnlyQuotedCorrectionsOnPointsThatArentHits() async throws {
        let q = TestData.seedQuestions()[0]
        let answer = "Notify within 7 days. The recipient must be bound by comparable protection."
        let llm = AIScriptedLLM { _ in
            AIPrompt.encode(AIPrompt.Grade.Output(points: [
                .init(index: 0, hit: true, evidence: "bound by comparable protection", contradicts: true),
                .init(index: 1, hit: false, evidence: "Notify within 7 days", contradicts: true),
                .init(index: 2, hit: false, evidence: "notify within 30 days", contradicts: true),
                .init(index: 3, hit: false, evidence: "", contradicts: false),
                .init(index: 9, hit: false, evidence: "Notify within 7 days", contradicts: true),
            ], feedback: ""))
        }
        let r = try await AnswerGrader.grade(question: q, answer: .trusted(answer), llm: llm)
        #expect(r.hits == [0])
        #expect(r.corrections == [1: "Notify within 7 days"])   // invented (2) and out-of-range (9) dropped
    }

    @Test func graderThroughFakeLLMHitsTheFirstHalfAndDropsTheBadItem() async throws {
        for q in TestData.seedQuestions().prefix(6) {
            let answer = "My answer covers the key requirements and the practical next steps for the client."
            let r = try await AnswerGrader.grade(question: q, answer: .trusted(answer), llm: FakeLLM())
            let n = q.rubric.count
            #expect(r.hits == Array(0..<((n + 1) / 2)))
            #expect(r.evidence.values.allSatisfy { $0 == "My answer covers the key requirements" })
        }
    }

    // MARK: Extraction

    @Test func extractorThroughFakeLLMKeepsTheAnchoredConceptsOnly() async throws {
        let s = AIFixtures.source()
        let out = try await ConceptExtractor.extract(source: s, passages: AIFixtures.passages, llm: FakeLLM())
        // 2 distinct passages in the batch → 2 real, anchored proposals; the fake model's 1 deliberately
        // bad (unanchored) item is dropped by the post-check.
        #expect(out.count == 2)
        #expect(Set(out.map(\.anchorPassageId)) == Set(AIFixtures.passages.map(\.id)))
        for p in out {
            let passage = try #require(AIFixtures.passages.first { $0.id == p.anchorPassageId })
            #expect(GroundingWall.contains(anchor: p.anchor, in: passage.text))
            #expect(p.concept.status == .proposed && p.concept.domain == "Data protection")
            #expect(p.concept.sourceIds == ["test-act"] && p.concept.jurisdiction == "SG")
            #expect(p.concept.passageIds.first == p.anchorPassageId)
        }
    }

    @Test func extractionSchemaLimitsDomainToTheTaxonomy() {
        guard case let .object(root) = AIPrompt.Extract.schema.schema,
              case let .object(props)? = root["properties"],
              case let .object(concepts)? = props["concepts"],
              case let .object(item)? = concepts["items"],
              case let .object(itemProps)? = item["properties"],
              case let .object(domain)? = itemProps["domain"] else { Issue.record("schema shape"); return }
        #expect(domain["enum"] == .array(Taxonomy.areas.map { .string($0.name) }))
        #expect(item["additionalProperties"] == .bool(false))
    }

    // MARK: Generation + verification

    @Test func generatorThroughFakeLLMReturnsOneVerifiedQuestionPerFormat() async {
        let qs = await Generator.generateVerified(concept: AIFixtures.concept, source: AIFixtures.source(),
                                                  passages: AIFixtures.passages, formats: [.issueSpot, .rule],
                                                  llm: FakeLLM(), now: AIFixtures.now)
        #expect(qs.map(\.format) == [.issueSpot, .rule])
        #expect(qs.map(\.category) == [.hypothetical, .operative])
        for q in qs {
            #expect(q.conceptIds == [AIFixtures.concept.id])
            #expect(q.origin == .generated(model: "claude-sonnet-5", promptVersion: AIPrompt.Generate.version))
            #expect(q.currency.status == .current)
            #expect(q.citations.allSatisfy { $0.source == "test-act" && $0.locator == "s 26" })
            #expect(q.citations.allSatisfy { GroundingWall.contains(anchor: $0.anchor, in: AIFixtures.passages[0].text) })
        }
    }

    @Test func generatorSetsCurrencyFromTheSourceAge() async {
        let old = AIFixtures.source(type: .statute, monthsOld: 13)
        let qs = await Generator.generateVerified(concept: AIFixtures.concept, source: old, passages: AIFixtures.passages,
                                                  formats: [.rule], llm: FakeLLM(), now: AIFixtures.now)
        #expect(qs.count == 1 && qs.first?.currency.status == .check)
        #expect(Generator.currency(of: AIFixtures.source(type: .textbook, monthsOld: 13), now: AIFixtures.now).status == .current)
        var superseded = AIFixtures.source()
        superseded.supersededBy = "test-act-2027"
        #expect(Generator.currency(of: superseded, now: AIFixtures.now).status == .stale)
    }

    @Test(.enabled(if: AIFixtures.wallIsReal))
    func generatorDropsAQuestionTheWallRejectsEvenIfTheVerifierApproves() async {
        let llm = AIScriptedLLM { req in
            if req.promptVersion == AIPrompt.Verify.version {
                return AIPrompt.encode(AIPrompt.Verify.Output(supported: true, unsupported: []))
            }
            let item = AIPrompt.Generate.Item(
                practiceContext: "Cloud outsourcing", prompt: "State the transfer rule and when it applies.",
                clause: "", options: [], answerIndex: -1,
                modelAnswer: "Transfers abroad need a comparable standard of protection (s 26).",
                rubric: (1...3).map { .init(point: "Point \($0)", cites: ["c1"]) },
                citations: [.init(id: "c1", passageId: "test-act#s-26", anchor: FakeLLM.invented)],
                timeSec: 90, difficulty: 2, currency: Currency(status: .current, note: ""),
                whyItMatters: "Every cross-border hosting deal.")
            return AIPrompt.encode(AIPrompt.Generate.Output(questions: [item]))
        }
        let qs = await Generator.generateVerified(concept: AIFixtures.concept, source: AIFixtures.source(),
                                                  passages: AIFixtures.passages, formats: [.rule], llm: llm, now: AIFixtures.now)
        #expect(qs.isEmpty)
    }

    @Test func verifierFailsClosed() async throws {
        let q = TestData.seedQuestions()[0]
        for (supported, unsupported, pass) in [(true, [String](), true), (true, ["s 99 says otherwise"], false),
                                               (false, [], false)] {
            let llm = AIScriptedLLM { _ in AIPrompt.encode(AIPrompt.Verify.Output(supported: supported, unsupported: unsupported)) }
            #expect(try await Verifier.verify(question: q, passages: AIFixtures.passages, llm: llm) == pass)
        }
        #expect(try await Verifier.verify(question: q, passages: [], llm: FakeLLM()) == false)
    }

    // MARK: Debriefs

    private let debrief = AIFixtures.turns([
        (.user, "[CLIENT A] pushed back on the cap again. We landed at 12 months' fees. Is a 2-year ramp-up normal?"),
        (.lex, "What did they open with?"),
        (.user, "They opened at 3 months, and we traded the cap for a data-loss carve-out."),
    ])

    @Test func followUpsThroughFakeLLMAreAtMostTwoShortQuestions() async throws {
        let qs = try await Debriefer.followUps(codename: "Heron", turns: debrief, llm: FakeLLM())
        #expect(qs.count == 2)
        #expect(qs.allSatisfy { $0.value.wordCount <= 25 })
        #expect(qs[0].value.contains("They opened at 3 months"))
    }

    @Test func debriefExtractionKeepsOnlyUserQuotes() async throws {
        let out = try await Debriefer.extract(codename: "Heron", matterId: "m-heron", turns: debrief,
                                              llm: FakeLLM(), now: AIFixtures.now)
        let userText = debrief.filter { $0.role == .user }.map(\.text.value)
        #expect(out.nuggets.count == 3)
        #expect(out.nuggets.allSatisfy { $0.matterId == "m-heron" && !$0.quotes.isEmpty })
        #expect(out.nuggets.flatMap(\.quotes).allSatisfy { q in userText.contains { $0.contains(q) } })
        #expect(out.toCheck.map(\.claim) == ["Is a 2-year ramp-up normal?"])

        let quotesLex = AIScriptedLLM { _ in
            AIPrompt.encode(AIPrompt.DebriefExtract.Output(nuggets: [
                .init(whatHappened: "Asked about the opening.", whatWorked: "", wording: "",
                      tags: .init(dealType: "", clauseFamily: "", side: ""), quotes: ["What did they open with?"]),
            ], toCheck: []))
        }
        let dropped = try await Debriefer.extract(codename: "Heron", matterId: "m-heron", turns: debrief,
                                                  llm: quotesLex, now: AIFixtures.now)
        #expect(dropped.nuggets.isEmpty)
    }
}
