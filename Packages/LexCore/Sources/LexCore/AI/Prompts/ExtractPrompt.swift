import Foundation

extension AIPrompt {
    /// ConceptExtractor: passages (cached context) → candidate concepts for triage.
    enum Extract {
        static let version = "extract-1"
        static let maxTokens = 2000

        static let system = register + """


        Task: extract the concepts a practitioner must know from the passages in the context. Each passage \
        is tagged <passage id="…" locator="…">.
        - A concept is one operative proposition: a rule, threshold, deadline, formality, element or \
        step-by-step framework that comes up in commercial work. No history, policy or academic debate.
        - statement: one or two plain sentences, stating only what the passage says.
        - domain: the practice area, from the allowed list. topic: short, e.g. "Trade marks · parallel imports".
        - law_tags: statutes and sections (e.g. "PDPA s 26"). practice_tags: deal settings (e.g. "SaaS MSA").
        - passage_ids: every passage that supports the statement, by id.
        - anchor: 6 to 15 consecutive words copied verbatim from the passage named in anchor_passage_id, \
        OCR errors and all. Never paraphrase an anchor.
        - Skip anything the passages do not support. Fewer, well-anchored concepts beat many weak ones.
        """

        static var schema: OutputSchema {
            OutputSchema(name: "extract", schema: object([
                "concepts": array(object([
                    "statement": string,
                    "domain": stringEnum(Taxonomy.areas.map(\.name)),
                    "topic": string,
                    "law_tags": array(string),
                    "practice_tags": array(string),
                    "passage_ids": array(string),
                    "anchor": string,
                    "anchor_passage_id": string,
                ])),
            ]))
        }

        struct Item: Codable {
            var statement: String; var domain: String; var topic: String
            var lawTags: [String]; var practiceTags: [String]; var passageIds: [String]
            var anchor: String; var anchorPassageId: String
        }
        struct Output: Codable { var concepts: [Item] }

        /// Source metadata only: never the title, which the user typed and the Redactor never saw.
        static func user(source: Source) -> RedactedText {
            .trusted("""
            <source type="\(source.type.rawValue)" jurisdiction="\(source.jurisdiction)" as_at="\(day(source.asAt))">
            Source domains: \(source.domains.joined(separator: ", "))
            </source>
            Extract the concepts from the passages in the context.
            """)
        }
    }
}
