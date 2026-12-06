import Foundation
import Testing
@testable import LexCore

/// RD2 / C8: a question made from the user's own practice note must never come back as a rule of law.
@Suite struct OwnNotesPromptTests {
    private static let note = Passage(
        id: "nugget-source-n1#note", sourceId: "nugget-source-n1", locator: "¶1",
        text: "Anchoring on twelve months of fees as the liability cap gave the other side a clean number. "
            + "When might this not apply: only tested on SaaS deals with one counterparty.")

    private static func ownNotes() -> Source {
        Source(id: "nugget-source-n1", title: "Practice note", shortName: "Your note", type: .ownNotes,
               asAt: AIFixtures.now, addedAt: AIFixtures.now)
    }

    private static let concept = Concept(id: "nugget-n1", statement: "Anchoring on a fees-based cap.",
                                         domain: "Negotiation", topic: "Liability cap", jurisdiction: "SG",
                                         passageIds: [note.id], sourceIds: ["nugget-source-n1"], status: .active)

    @Test func ownNotesPromptCarriesTheFramingAndAGeneralOneDoesNot() {
        let own = AIPrompt.Generate.user(concept: Self.concept, source: Self.ownNotes(), format: .rule).value
        #expect(own.contains("not legal authority"))
        #expect(own.contains("Your note records"))
        #expect(own.contains("never states a general rule of law"))

        let general = AIPrompt.Generate.user(concept: AIFixtures.concept, source: AIFixtures.source(), format: .rule).value
        #expect(!general.contains("<own_notes>"))
        #expect(!general.contains("not legal authority"))
        #expect(AIPrompt.Generate.version != "generate-1")
    }

    @Test func fakeOwnNotesQuestionsAttributeToTheNoteAndPassTheWall() async {
        let source = Self.ownNotes()
        let qs = await Generator.generateVerified(concept: Self.concept, source: source, passages: [Self.note],
                                                  formats: [.issueSpot, .rule], llm: FakeLLM(), now: AIFixtures.now)
        #expect(qs.count == 2)
        for q in qs {
            #expect(!q.prompt.localizedCaseInsensitiveContains("state the rule"))
            #expect(q.prompt.contains("your note"))
            #expect(q.modelAnswer.hasPrefix("Your note records"))
            #expect(GroundingWall.check(q, sources: [source.id: source], passages: [Self.note]).isEmpty)
        }
    }
}
