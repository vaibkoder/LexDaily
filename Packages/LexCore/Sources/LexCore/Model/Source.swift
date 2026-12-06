import Foundation

public enum SourceType: String, Codable, Sendable, Hashable, CaseIterable {
    case precedent, textbook, statute, guidance
    case caseNote = "case-note", clientAlert = "client-alert", ownNotes = "own-notes"
}

public struct Source: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var title: String
    public var shortName: String
    public var type: SourceType
    public var jurisdiction: String
    public var asAt: Date
    public var domains: [String]
    public var licenceNote: String
    public var clientDerived: Bool
    public var currencyWarning: String?
    public var addedAt: Date
    public var supersededBy: String?
    public var isSeed: Bool                // from data/sources.json: read-only, no passages, skipped by Staleness

    public init(id: String, title: String, shortName: String, type: SourceType,
                jurisdiction: String = "SG", asAt: Date, domains: [String] = [],
                licenceNote: String = "", clientDerived: Bool = false, currencyWarning: String? = nil,
                addedAt: Date, supersededBy: String? = nil, isSeed: Bool = false) {
        self.id = id
        self.title = title
        self.shortName = shortName
        self.type = type
        self.jurisdiction = jurisdiction
        self.asAt = asAt
        self.domains = domains
        self.licenceNote = licenceNote
        self.clientDerived = clientDerived
        self.currencyWarning = currencyWarning
        self.addedAt = addedAt
        self.supersededBy = supersededBy
        self.isSeed = isSeed
    }
}

public struct Passage: Identifiable, Codable, Sendable, Hashable {
    public var id: String          // "<sourceId>#<locator-slug>"
    public var sourceId: String
    public var locator: String
    public var text: String        // stored post-redaction

    public init(id: String, sourceId: String, locator: String, text: String) {
        self.id = id
        self.sourceId = sourceId
        self.locator = locator
        self.text = text
    }
}
