import Foundation

public struct AnonymisationOptions: Codable, Sendable, Hashable {
    public var namesToPlaceholders: Bool
    public var amountsToRanges: Bool
    public var datesToMonths: Bool
    public var hideSector: Bool

    public init(namesToPlaceholders: Bool = true, amountsToRanges: Bool = true,
                datesToMonths: Bool = false, hideSector: Bool = false) {
        self.namesToPlaceholders = namesToPlaceholders
        self.amountsToRanges = amountsToRanges
        self.datesToMonths = datesToMonths
        self.hideSector = hideSector
    }
}

public struct NuggetTags: Codable, Sendable, Hashable {
    public var dealType: String?
    public var clauseFamily: String?
    public var side: String?

    public init(dealType: String? = nil, clauseFamily: String? = nil, side: String? = nil) {
        self.dealType = dealType
        self.clauseFamily = clauseFamily
        self.side = side
    }
}

public struct Nugget: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var matterId: String?
    public var whatHappened: String   // stored anonymised
    public var whatWorked: String     // stored anonymised
    public var wording: String?
    /// The user's own limits on the note ("only for SG-law contracts", "one client's view") — kept
    /// verbatim so practice never turns personal experience into an unqualified rule. Anonymised.
    public var caveats: String?
    /// Where the note came from, in the user's words (a precedent, a partner's comment). Anonymised.
    public var sourceNote: String?
    public var tags: NuggetTags
    public var anonymisation: AnonymisationOptions
    public var createdAt: Date
    public var fromDebriefId: String?
    public var quotes: [String]

    public init(id: String, matterId: String? = nil, whatHappened: String, whatWorked: String,
                wording: String? = nil, caveats: String? = nil, sourceNote: String? = nil,
                tags: NuggetTags, anonymisation: AnonymisationOptions,
                createdAt: Date, fromDebriefId: String? = nil, quotes: [String] = []) {
        self.id = id
        self.matterId = matterId
        self.whatHappened = whatHappened
        self.whatWorked = whatWorked
        self.wording = wording
        self.caveats = caveats
        self.sourceNote = sourceNote
        self.tags = tags
        self.anonymisation = anonymisation
        self.createdAt = createdAt
        self.fromDebriefId = fromDebriefId
        self.quotes = quotes
    }
}

public struct DebriefCadence: Codable, Sendable, Hashable {
    public var weekday: Int   // 1 = Sun … 7 = Sat
    public var hour: Int
    public var minute: Int

    public init(weekday: Int, hour: Int, minute: Int) {
        self.weekday = weekday
        self.hour = hour
        self.minute = minute
    }
}

public struct Matter: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var codename: String
    public var dealType: String?
    public var side: String?
    public var cadence: DebriefCadence?
    public var quietDays: Int?
    public var lastDebriefAt: Date?
    public var active: Bool

    public init(id: String, codename: String, dealType: String? = nil, side: String? = nil,
                cadence: DebriefCadence? = nil, quietDays: Int? = nil, lastDebriefAt: Date? = nil,
                active: Bool = true) {
        self.id = id
        self.codename = codename
        self.dealType = dealType
        self.side = side
        self.cadence = cadence
        self.quietDays = quietDays
        self.lastDebriefAt = lastDebriefAt
        self.active = active
    }
}

/// DEVICE-ONLY: never exported, never in a prompt.
public struct AliasEntry: Codable, Sendable, Hashable {
    public var realName: String
    public var placeholder: String

    public init(realName: String, placeholder: String) {
        self.realName = realName
        self.placeholder = placeholder
    }
}

public enum DebriefRole: String, Codable, Sendable, Hashable, CaseIterable { case user, lex }

/// Always post-redaction.
public struct DebriefTurn: Codable, Sendable, Hashable {
    public var role: DebriefRole
    public var text: RedactedText
    public var at: Date

    public init(role: DebriefRole, text: RedactedText, at: Date) {
        self.role = role
        self.text = text
        self.at = at
    }
}

public struct Debrief: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var matterId: String
    public var turns: [DebriefTurn]
    public var createdAt: Date
    public var keepTranscript: Bool

    public init(id: String, matterId: String, turns: [DebriefTurn], createdAt: Date, keepTranscript: Bool) {
        self.id = id
        self.matterId = matterId
        self.turns = turns
        self.createdAt = createdAt
        self.keepTranscript = keepTranscript
    }
}

public struct ToCheckItem: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var claim: String
    public var quote: String
    public var matterId: String?
    public var createdAt: Date
    public var resolved: Bool

    public init(id: String, claim: String, quote: String, matterId: String? = nil,
                createdAt: Date, resolved: Bool = false) {
        self.id = id
        self.claim = claim
        self.quote = quote
        self.matterId = matterId
        self.createdAt = createdAt
        self.resolved = resolved
    }
}
