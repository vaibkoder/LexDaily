import Foundation

/// Derives its output from the request (§7). Used in builds, tests and demo mode; never touches the network.
/// Every task's output includes ONE deliberately bad item that the task's post-check must drop.
public struct FakeLLM: LLMClient {
    public init() {}

    public func run(_ req: LLMRequest) async throws -> JSONValue {
        #if DEBUG
        let escaped = req.user.value.replacingOccurrences(of: "\n", with: "\\n")
        NSLog("%@", "[FakeLLM] \(req.promptVersion) user=\(escaped)")
        #endif
        let user = req.user.value
        let passage = req.cachedContext.first.flatMap { Self.passage(in: $0.value) }
        switch req.promptVersion {
        case AIPrompt.Grade.version: return AIPrompt.encode(Self.grade(user))
        case AIPrompt.Extract.version:
            let passages = req.cachedContext.compactMap { Self.passage(in: $0.value) }
            return AIPrompt.encode(Self.extract(user, passages))
        case AIPrompt.Generate.version: return AIPrompt.encode(Self.generate(user, passage))
        case AIPrompt.Verify.version: return AIPrompt.encode(Self.verify(user, req.cachedContext.map(\.value)))
        case AIPrompt.FollowUp.version: return AIPrompt.encode(Self.followUps(user))
        case AIPrompt.DebriefExtract.version: return AIPrompt.encode(Self.debriefExtract(user))
        case AIGate.pingVersion: return .object(["ok": .bool(true)])
        default: throw AIError.badOutput("FakeLLM has no script for \(req.promptVersion)")
        }
    }

    static let invented = "the fake model invented this sentence and it appears nowhere"

    // MARK: Tasks

    /// First ⌈n/2⌉ points hit with the answer's first 6 words; BAD: the last point "hit" with invented evidence.
    private static func grade(_ user: String) -> AIPrompt.Grade.Output {
        let n = user.components(separatedBy: "<point index=\"").count - 1
        let evidence = AIPrompt.words(between(user, "<answer>\n", "\n</answer>", last: true) ?? "", 6)
        let hitCount = (n + 1) / 2
        var points = (0..<n).map { AIPrompt.Grade.Point(index: $0, hit: $0 < hitCount, evidence: $0 < hitCount ? evidence : "") }
        let bad = hitCount < n ? n - 1 : n   // with n == 1 the bad hit is out of range instead
        points.removeAll { $0.index == bad }
        points.append(.init(index: bad, hit: true, evidence: invented))
        return .init(points: points, feedback: "You covered points 1–\(hitCount) of \(n). Look again at the rest in the model answer.")
    }

    /// 2–3 distinct concepts, each anchored on 8 words of a different passage in the batch where the batch
    /// has that many (a lone passage yields a second anchor from its own later words instead); BAD: one
    /// extra item anchored on invented text that appears in no passage.
    private static func extract(_ user: String, _ passages: [FakePassage]) -> AIPrompt.Extract.Output {
        guard let first = passages.first else { return .init(concepts: []) }
        let hinted = (between(user, "Source domains: ", "\n") ?? "").components(separatedBy: ", ")
        let domain = hinted.first { name in Taxonomy.areas.contains { $0.name == name } } ?? Taxonomy.areas[0].name
        func item(_ statement: String, anchor: String, passageId: String, locator: String) -> AIPrompt.Extract.Item {
            .init(statement: statement, domain: domain, topic: "From \(locator)", lawTags: [], practiceTags: [],
                  passageIds: [passageId], anchor: anchor, anchorPassageId: passageId)
        }
        let realCount = min(3, max(2, passages.count))
        let real: [AIPrompt.Extract.Item] = (0..<realCount).map { i in
            let p = passages[i % passages.count]
            // A repeat pass over the same passage (only when the batch is too small) skips its first 8
            // words so the anchor, and so the statement, still differs from the first pass.
            let text = i < passages.count ? p.text : p.text.split(separator: " ").dropFirst(8).joined(separator: " ")
            let anchor = AIPrompt.words(text, 8)
            return item("Per \(p.locator): \(anchor)…", anchor: anchor, passageId: p.id, locator: p.locator)
        }
        let bad = item("An unsupported proposition the fake model made up.", anchor: invented,
                       passageId: first.id, locator: first.locator)
        return .init(concepts: real + [bad])
    }

    /// BAD first (an invented anchor), then a question anchored on 8 words of the first passage.
    private static func generate(_ user: String, _ p: FakePassage?) -> AIPrompt.Generate.Output {
        guard let p else { return .init(questions: []) }
        let format = between(user, "<format>", "</format>").flatMap(QuestionFormat.init(rawValue:)) ?? .rule
        let anchor = AIPrompt.words(p.text, 8)
        if user.contains("type=\"\(SourceType.ownNotes.rawValue)\"") {
            return .init(questions: [ownNoteItem(invented, format, p), ownNoteItem(anchor, format, p)])
        }
        func item(_ anchor: String) -> AIPrompt.Generate.Item {
            let hypothetical = Generator.category(of: format) == .hypothetical
            return .init(
                practiceContext: "Commercial contracts",
                prompt: hypothetical
                    ? "Your client, a Singapore SaaS provider, asks how the rule at \(p.locator) applies to its new customer contract. What are the issues?"
                    : "State the rule at \(p.locator) and when it applies in a commercial deal.",
                clause: format == .clauseClinic ? "The Supplier may change these terms at any time without notice." : "",
                options: [], answerIndex: -1,
                modelAnswer: "The source at \(p.locator) says: \"\(anchor)\". Apply that to the facts and advise the client accordingly.",
                rubric: [
                    .init(point: "Identifies the rule at \(p.locator)", cites: ["c1"]),
                    .init(point: "Applies it to the client's facts", cites: ["c1"]),
                    .init(point: "Gives a practical next step", cites: ["c1"]),
                ],
                citations: [.init(id: "c1", passageId: p.id, anchor: anchor)],
                timeSec: 120, difficulty: 2, currency: Currency(status: .current, note: ""),
                whyItMatters: "This comes up whenever the clause is negotiated.")
        }
        return .init(questions: [item(invented), item(anchor)])
    }

    /// The own-notes branch (C8): recall what the user's note records, attributed to the note — never
    /// "state the rule", never a general rule of law.
    private static func ownNoteItem(_ anchor: String, _ format: QuestionFormat, _ p: FakePassage) -> AIPrompt.Generate.Item {
        let hypothetical = Generator.category(of: format) == .hypothetical
        return .init(
            practiceContext: "Your own practice note",
            prompt: hypothetical
                ? "A new deal raises the same point as your note at \(p.locator). What does your note record worked, and when might it not apply?"
                : "What does your note at \(p.locator) record worked, and what limits does it note?",
            clause: format == .clauseClinic ? "The Supplier may change these terms at any time without notice." : "",
            options: [], answerIndex: -1,
            modelAnswer: "Your note records: \"\(anchor)\". That is your own experience on one matter, not a rule of law; "
                + "check it fits this deal and keep any limits your note records.",
            rubric: [
                .init(point: "Recalls what your note at \(p.locator) records worked", cites: ["c1"]),
                .init(point: "Keeps the limits your note records", cites: ["c1"]),
                .init(point: "Checks the approach fits this deal", cites: ["c1"]),
            ],
            citations: [.init(id: "c1", passageId: p.id, anchor: anchor)],
            timeSec: 90, difficulty: 2, currency: Currency(status: .current, note: ""),
            whyItMatters: "Your own knowhow, ready the next time this point comes up.")
    }

    /// Lists the anchors the cached passages don't contain. BAD: always claims `supported: true`.
    private static func verify(_ user: String, _ context: [String]) -> AIPrompt.Verify.Output {
        let anchors = user.components(separatedBy: "<citation ").dropFirst().compactMap { between($0, ">", "</citation>") }
        let missing = anchors.filter { a in !context.contains { GroundingWall.contains(anchor: a, in: $0) } }
        return .init(supported: true, unsupported: missing)
    }

    /// Two short questions echoing the last user turn; BAD: a third that is far over 25 words.
    private static func followUps(_ user: String) -> AIPrompt.FollowUp.Output {
        let last = userTurns(user).last.map { AIPrompt.words($0, 5) } ?? "that"
        return .init(questions: [
            "You said \"\(last)…\". What did the other side ask for first?",
            "What wording finally landed, and why did it work?",
            "Could you walk me through, in as much detail as you can remember, every single step of the negotiation "
                + "from the very first draft to the final signed version, including who said what?",
        ])
    }

    /// One nugget per user sentence (quoting it); a to-check item for any question the user asked;
    /// BAD: a nugget and a to-check item quoting words the user never said.
    private static func debriefExtract(_ user: String) -> AIPrompt.DebriefExtract.Output {
        let sentences = userTurns(user).flatMap(Self.sentences)
        let tags = AIPrompt.DebriefExtract.Tags(dealType: "", clauseFamily: "", side: "")
        var nuggets = sentences.filter { !$0.hasSuffix("?") }.prefix(3).map {
            AIPrompt.DebriefExtract.NuggetItem(whatHappened: $0, whatWorked: "Worth reusing on similar deals.",
                                               wording: "", tags: tags, quotes: [$0])
        }
        nuggets.append(.init(whatHappened: "Something the user never said.", whatWorked: "", wording: "", tags: tags,
                             quotes: [invented]))
        var checks = sentences.filter { $0.hasSuffix("?") }.map { AIPrompt.DebriefExtract.CheckItem(claim: $0, quote: $0) }
        checks.append(.init(claim: "An unquoted claim.", quote: invented))
        return .init(nuggets: nuggets, toCheck: checks)
    }

    // MARK: Parsing our own prompt formats

    private struct FakePassage { var id: String; var locator: String; var text: String }

    private static func passage(in block: String) -> FakePassage? {
        guard let id = between(block, "<passage id=\"", "\""),
              let locator = between(block, "locator=\"", "\""),
              let text = between(block, "\">\n", "\n</passage>") else { return nil }
        return FakePassage(id: id, locator: locator, text: text)
    }

    private static func userTurns(_ user: String) -> [String] {
        user.components(separatedBy: "<turn role=\"user\">").dropFirst().compactMap { between($0, "", "</turn>") }
    }

    private static func sentences(_ s: String) -> [String] {
        var out: [String] = []
        s.enumerateSubstrings(in: s.startIndex..<s.endIndex, options: .bySentences) { sub, _, _, _ in
            if let t = sub?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { out.append(t) }
        }
        return out
    }

    private static func between(_ s: String, _ start: String, _ end: String, last: Bool = false) -> String? {
        let lower: String.Index
        if start.isEmpty {
            lower = s.startIndex
        } else {
            guard let r = last ? s.range(of: start, options: .backwards) : s.range(of: start) else { return nil }
            lower = r.upperBound
        }
        guard let e = s.range(of: end, range: lower..<s.endIndex) else { return nil }
        return String(s[lower..<e.lowerBound])
    }
}
