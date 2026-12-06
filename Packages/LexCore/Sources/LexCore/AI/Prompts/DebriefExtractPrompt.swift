import Foundation

extension AIPrompt {
    /// Debriefer.extract: transcript → candidate nuggets (each quoting the user) and a to-check list.
    enum DebriefExtract {
        static let version = "debrief-extract-1"
        static let maxTokens = 1500

        static let system = register + """


        Task: turn the user's debrief of a matter into knowhow nuggets. Placeholders such as [CLIENT A] or \
        [AMOUNT] stand for redacted details: keep them exactly as they are.
        - A nugget is one reusable practice point: what happened, what worked, and (if the user gave it) the \
        wording that worked. tags: deal_type, clause_family and side, or "" when unknown. wording: "" if none.
        - quotes: 1 to 3 short passages copied verbatim from the user's own turns that support the nugget. \
        Never quote Lex's turns and never paraphrase a quote.
        - to_check: claims the user was unsure of, or asked about (e.g. "is a 2-year ramp-up normal?"). \
        Each has the claim and a verbatim quote from the user's turns. These are never turned into questions.
        - Do not add law or market practice the user did not say.
        """

        static let schema = OutputSchema(name: "debrief_extract", schema: object([
            "nuggets": array(object([
                "what_happened": string,
                "what_worked": string,
                "wording": string,
                "tags": object(["deal_type": string, "clause_family": string, "side": string]),
                "quotes": array(string),
            ])),
            "to_check": array(object(["claim": string, "quote": string])),
        ]))

        struct Tags: Codable { var dealType: String; var clauseFamily: String; var side: String }
        struct NuggetItem: Codable {
            var whatHappened: String; var whatWorked: String; var wording: String; var tags: Tags; var quotes: [String]
        }
        struct CheckItem: Codable { var claim: String; var quote: String }
        struct Output: Codable { var nuggets: [NuggetItem]; var toCheck: [CheckItem] }

        static func user(codename: String, turns: [DebriefTurn]) -> RedactedText {
            .trusted(transcript(codename: codename, turns: turns) + "\nExtract the nuggets and the to-check items.")
        }
    }
}
