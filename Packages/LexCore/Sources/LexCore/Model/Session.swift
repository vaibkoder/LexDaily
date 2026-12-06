import Foundation

public enum SessionBlock: String, Codable, Sendable, Hashable, CaseIterable { case warmUp, scenario, clinic, explain }

public enum ProbeKind: String, Codable, Sendable, Hashable, CaseIterable { case rust, coverage, confidentlyWrong }

public struct SessionItem: Identifiable, Codable, Sendable, Hashable {
    public var id: String            // question id
    public var question: Question
    public var block: SessionBlock
    public var probe: ProbeKind?

    public init(id: String, question: Question, block: SessionBlock, probe: ProbeKind? = nil) {
        self.id = id
        self.question = question
        self.block = block
        self.probe = probe
    }
}

public struct ItemOutcome: Codable, Sendable, Hashable {
    public var confidence: Confidence?
    public var response: String?
    public var grader: GraderKind
    public var rubricHits: [Int]
    public var mcqCorrect: Bool?
    public var overridden: Bool
    public var disputed: Bool
    public var flag: FlagReason?
    public var activeSeconds: Int    // format view: wall-clock from its onAppear to onDone, capped at 600; no pause handling

    public init(confidence: Confidence? = nil, response: String? = nil, grader: GraderKind, rubricHits: [Int],
                mcqCorrect: Bool? = nil, overridden: Bool = false, disputed: Bool = false, flag: FlagReason? = nil,
                activeSeconds: Int) {
        self.confidence = confidence
        self.response = response
        self.grader = grader
        self.rubricHits = rubricHits
        self.mcqCorrect = mcqCorrect
        self.overridden = overridden
        self.disputed = disputed
        self.flag = flag
        self.activeSeconds = activeSeconds
    }
}
