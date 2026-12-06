import Foundation

// Mirrors data/questions/SCHEMA.md exactly: the seed JSON decodes unchanged through JSONCoding.decoder.

public enum QuestionCategory: String, Codable, Sendable, Hashable, CaseIterable { case hypothetical, operative }

public enum QuestionFormat: String, Codable, Sendable, Hashable, CaseIterable {
    case issueSpot = "issue-spot", clauseClinic = "clause-clinic", explainIt = "explain-it", rule, framework, distinguish
}

public enum CurrencyStatus: String, Codable, Sendable, Hashable, CaseIterable { case current, check, stale }

public struct RubricPoint: Codable, Sendable, Hashable {
    public var point: String
    public var cites: [String]
    public var concepts: [String]?

    public init(point: String, cites: [String], concepts: [String]? = nil) {
        self.point = point
        self.cites = cites
        self.concepts = concepts
    }
}

public struct Citation: Codable, Sendable, Hashable {
    public var id: String
    public var source: String
    public var locator: String
    public var anchor: String

    public init(id: String, source: String, locator: String, anchor: String) {
        self.id = id
        self.source = source
        self.locator = locator
        self.anchor = anchor
    }
}

public struct Currency: Codable, Sendable, Hashable {
    public var status: CurrencyStatus
    public var note: String

    public init(status: CurrencyStatus, note: String) {
        self.status = status
        self.note = note
    }
}

public enum QuestionOrigin: Sendable, Hashable {
    case seed
    case generated(model: String, promptVersion: String)
    case nugget(nuggetId: String)
}

// Hand-written: {"kind":"seed"} · {"kind":"generated","model":…,"prompt_version":…} · {"kind":"nugget","nugget_id":…}
// CodingKeys are camelCase so JSONCoding's snake_case strategies map them.
extension QuestionOrigin: Codable {
    private enum CodingKeys: String, CodingKey { case kind, model, promptVersion, nuggetId }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .kind) {
        case "seed":
            self = .seed
        case "generated":
            self = .generated(model: try c.decode(String.self, forKey: .model),
                              promptVersion: try c.decode(String.self, forKey: .promptVersion))
        case "nugget":
            self = .nugget(nuggetId: try c.decode(String.self, forKey: .nuggetId))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "unknown origin \(other)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .seed:
            try c.encode("seed", forKey: .kind)
        case let .generated(model, promptVersion):
            try c.encode("generated", forKey: .kind)
            try c.encode(model, forKey: .model)
            try c.encode(promptVersion, forKey: .promptVersion)
        case let .nugget(nuggetId):
            try c.encode("nugget", forKey: .kind)
            try c.encode(nuggetId, forKey: .nuggetId)
        }
    }
}

public struct Question: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var domain: String
    public var topic: String
    public var category: QuestionCategory
    public var format: QuestionFormat
    public var practiceContext: String
    public var prompt: String
    public var clause: String?
    public var options: [String]?
    public var answerIndex: Int?
    public var modelAnswer: String
    public var rubric: [RubricPoint]
    public var citations: [Citation]
    public var confusableWith: String?
    public var timeSec: Int
    public var difficulty: Int
    public var currency: Currency
    public var whyItMatters: String
    public var conceptIds: [String]?      // nil for seeds ⇒ [id]
    public var origin: QuestionOrigin?    // nil ⇒ .seed
    public var retiredReason: String?

    public init(id: String, domain: String, topic: String,
                category: QuestionCategory, format: QuestionFormat,
                practiceContext: String, prompt: String, clause: String? = nil,
                options: [String]? = nil, answerIndex: Int? = nil,
                modelAnswer: String, rubric: [RubricPoint], citations: [Citation],
                confusableWith: String? = nil, timeSec: Int, difficulty: Int,
                currency: Currency, whyItMatters: String,
                conceptIds: [String]? = nil, origin: QuestionOrigin? = nil,
                retiredReason: String? = nil) {
        self.id = id
        self.domain = domain
        self.topic = topic
        self.category = category
        self.format = format
        self.practiceContext = practiceContext
        self.prompt = prompt
        self.clause = clause
        self.options = options
        self.answerIndex = answerIndex
        self.modelAnswer = modelAnswer
        self.rubric = rubric
        self.citations = citations
        self.confusableWith = confusableWith
        self.timeSec = timeSec
        self.difficulty = difficulty
        self.currency = currency
        self.whyItMatters = whyItMatters
        self.conceptIds = conceptIds
        self.origin = origin
        self.retiredReason = retiredReason
    }
}
