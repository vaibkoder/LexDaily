import Foundation

extension AIPrompt {
    /// Verifier: after the grounding wall, "is each claim actually supported by its cited passage?"
    enum Verify {
        static let version = "verify-1"
        static let maxTokens = 600

        static let system = register + """


        Task: check a generated practice question against the passages in the context (each tagged \
        <passage id="…" locator="…">). You are a strict second reader.
        - List in `unsupported` every legal proposition in the prompt, model answer or rubric that the cited \
        passages do not support, or that states law from outside them. Quote each briefly.
        - supported is true only if `unsupported` is empty. When in doubt, it is not supported.
        """

        static let schema = OutputSchema(name: "verify", schema: object([
            "supported": boolean,
            "unsupported": array(string),
        ]))

        struct Output: Codable { var supported: Bool; var unsupported: [String] }

        static func user(question q: Question, passageIdByCitation: [String: String]) -> RedactedText {
            var s = "<question format=\"\(q.format.rawValue)\">\n\(q.prompt)\n</question>\n"
            if let clause = q.clause { s += "<clause>\n\(clause)\n</clause>\n" }
            s += "<model_answer>\n\(q.modelAnswer)\n</model_answer>\n<rubric>\n"
            for p in q.rubric { s += "<point cites=\"\(p.cites.joined(separator: ","))\">\(p.point)</point>\n" }
            s += "</rubric>\n<citations>\n"
            for c in q.citations {
                let pid = passageIdByCitation[c.id] ?? ""
                s += "<citation id=\"\(attr(c.id))\" passage=\"\(attr(pid))\" locator=\"\(attr(c.locator))\">\(c.anchor)</citation>\n"
            }
            s += "</citations>"
            return .trusted(s)
        }
    }
}
