import Foundation

public enum ConceptStatus: String, Codable, Sendable, Hashable, CaseIterable { case proposed, active, stale, retired }

public enum FSRSPhase: String, Codable, Sendable, Hashable, CaseIterable { case new, learning, review, relearning }

public struct Concept: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var statement: String
    public var domain: String
    public var topic: String
    public var lawTags: [String]
    public var practiceTags: [String]
    public var jurisdiction: String
    public var passageIds: [String]
    public var sourceIds: [String]
    public var status: ConceptStatus
    public var sensitive: Bool

    public init(id: String, statement: String, domain: String, topic: String,
                lawTags: [String] = [], practiceTags: [String] = [], jurisdiction: String = "SG",
                passageIds: [String] = [], sourceIds: [String] = [], status: ConceptStatus, sensitive: Bool = false) {
        self.id = id
        self.statement = statement
        self.domain = domain
        self.topic = topic
        self.lawTags = lawTags
        self.practiceTags = practiceTags
        self.jurisdiction = jurisdiction
        self.passageIds = passageIds
        self.sourceIds = sourceIds
        self.status = status
        self.sensitive = sensitive
    }
}

public struct ConceptState: Codable, Sendable, Hashable {
    public var conceptId: String
    public var stability: Double
    public var difficulty: Double
    public var due: Date
    public var reps: Int
    public var lapses: Int
    public var lastReview: Date?
    public var phase: FSRSPhase

    public init(conceptId: String, stability: Double, difficulty: Double, due: Date,
                reps: Int, lapses: Int, lastReview: Date? = nil, phase: FSRSPhase) {
        self.conceptId = conceptId
        self.stability = stability
        self.difficulty = difficulty
        self.due = due
        self.reps = reps
        self.lapses = lapses
        self.lastReview = lastReview
        self.phase = phase
    }
}
