import Foundation

extension AIPrompt {
    /// Generator: one concept + its passages (cached context) → one question in the SCHEMA.md shape.
    enum Generate {
        static let version = "generate-2"   // 2: own-notes framing (RD2)
        static let maxTokens = 2000

        static let system = register + """


        Task: write ONE practice question for the concept below, in the requested format, grounded only in \
        the passages in the context (each tagged <passage id="…" locator="…">). Return it as the single item \
        of `questions`.

        Formats. Hypothetical: issue-spot (facts + "what are the issues?"), clause-clinic (an invented clause \
        in `clause` to critique), explain-it (explain to a client in N sentences). Operative: rule (a rule, \
        threshold or deadline), framework (the steps in order), distinguish (tell apart confusable rules; \
        optional 4 MCQ `options` with `answer_index`, else options [] and answer_index -1).

        Fields:
        - practice_context: the commercial setting where this comes up.
        - prompt: what the user sees. Hypotheticals: at most 110 words of facts plus the ask.
        - clause: clause-clinic only (invented text); otherwise "".
        - model_answer: at most 170 words, practitioner register, cites sections/paras inline.
        - rubric: 3 to 5 checkable key points; each cites at least one citation id.
        - citations: id ("c1", "c2"…), passage_id (the passage it comes from), and anchor.
        - time_sec: realistic answer time in seconds. difficulty: 1 junior associate, 2 mid-level, 3 senior.
        - why_it_matters: one line: when this bites in real deal work.

        Anchor rules (the grounding wall):
        - `anchor` is copied verbatim from the passage text: 6–15 words, OCR errors and all.
        - Keep anchors short. They are pointers, not reproductions. Copyrighted textbook text must never be \
        copied at length.

        Content rules:
        - No theoretical or academic questions. Nothing on justifications, history, policy or "discuss". \
        Every question is either:
          - hypothetical: a realistic commercial fact pattern, clause or client ask, or
          - operative: a rule, threshold, deadline, formality or step-by-step framework that practitioners \
        navigate often in commercial work.
        - Every legal proposition in `model_answer` must be supported by a rubric point's citation. Don't add \
        law from memory. If you know the law has moved since the source's as-at date, set `currency.status` \
        to `check` or `stale` and say what to verify in `note`. Never put the newer law into the answer.
        - Stay within the source's jurisdiction. Use invented party names only, never real ones.
        """

        static let schema = OutputSchema(name: "generate", schema: object([
            "questions": array(object([
                "practice_context": string,
                "prompt": string,
                "clause": string,
                "options": array(string),
                "answer_index": integer,
                "model_answer": string,
                "rubric": array(object(["point": string, "cites": array(string)])),
                "citations": array(object(["id": string, "passage_id": string, "anchor": string])),
                "time_sec": integer,
                "difficulty": integer,
                "currency": object(["status": stringEnum(CurrencyStatus.allCases.map(\.rawValue)), "note": string]),
                "why_it_matters": string,
            ])),
        ]))

        struct Point: Codable { var point: String; var cites: [String] }
        struct Cite: Codable { var id: String; var passageId: String; var anchor: String }
        struct Item: Codable {
            var practiceContext: String; var prompt: String; var clause: String
            var options: [String]; var answerIndex: Int; var modelAnswer: String
            var rubric: [Point]; var citations: [Cite]
            var timeSec: Int; var difficulty: Int; var currency: Currency; var whyItMatters: String
        }
        struct Output: Codable { var questions: [Item] }

        static func user(concept: Concept, source: Source, format: QuestionFormat) -> RedactedText {
            .trusted("""
            <concept domain="\(attr(concept.domain))" topic="\(attr(concept.topic))" jurisdiction="\(concept.jurisdiction)">
            \(concept.statement)
            </concept>
            <source type="\(source.type.rawValue)" jurisdiction="\(source.jurisdiction)" as_at="\(day(source.asAt))"/>
            <format>\(format.rawValue)</format>
            Write one \(format.rawValue) question for this concept, citing only the passages in the context.\(source.type == .ownNotes ? "\n" + ownNotesFraming : "")
            """)
        }

        /// Added to the user turn when the source is the user's own practice note (C8): personal
        /// experience must never come back as an unqualified rule of law.
        static let ownNotesFraming = """
        <own_notes>
        These passages are the user's own practice note (their knowhow), not legal authority.
        - Ask the user to recall what their note records worked and any limits it states (e.g. "What does \
        your note record…"). Never ask them to "state the rule" or treat the note as law.
        - model_answer attributes every point to the note ("Your note records…"), keeps any caveats or \
        limits the note states, and never states a general rule of law.
        - Rubric points check recall of the note, not of the law.
        </own_notes>
        """
    }
}
