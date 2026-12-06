import Foundation

public enum Confidence: String, Codable, Sendable, Hashable, CaseIterable { case sure, thinkSo = "think-so", guessing }

/// Not "Rating": swift-fsrs exports its own `Rating`.
public enum ReviewRating: Int, Codable, Sendable, Hashable, CaseIterable { case again = 1, hard, good, easy }

public enum GraderKind: String, Codable, Sendable, Hashable, CaseIterable { case selfGraded = "self", auto, ai }

public enum FlagReason: String, Codable, Sendable, Hashable, CaseIterable {
    case wrongLaw = "wrong-law", outOfDate = "out-of-date", notUseful = "not-useful", other
}

public struct ReviewEvent: Identifiable, Codable, Sendable, Hashable {
    public var id: UUID
    public var seq: Int              // EventLog fills seq / prevHash / hash
    public var prevHash: String
    public var hash: String
    public var questionId: String
    public var sessionId: UUID
    public var shownAt: Date
    public var answeredAt: Date
    public var activeSeconds: Int
    public var confidence: Confidence?
    public var response: String?     // the user's redacted answer, or the MCQ index
    public var grader: GraderKind
    public var rubricHits: [Int]
    public var conceptRatings: [String: ReviewRating]
    public var overridden: Bool
    public var disputed: Bool
    public var flag: FlagReason?

    public init(id: UUID, seq: Int = 0, prevHash: String = "", hash: String = "",
                questionId: String, sessionId: UUID, shownAt: Date, answeredAt: Date, activeSeconds: Int,
                confidence: Confidence? = nil, response: String? = nil, grader: GraderKind,
                rubricHits: [Int], conceptRatings: [String: ReviewRating],
                overridden: Bool, disputed: Bool, flag: FlagReason? = nil) {
        self.id = id
        self.seq = seq
        self.prevHash = prevHash
        self.hash = hash
        self.questionId = questionId
        self.sessionId = sessionId
        self.shownAt = shownAt
        self.answeredAt = answeredAt
        self.activeSeconds = activeSeconds
        self.confidence = confidence
        self.response = response
        self.grader = grader
        self.rubricHits = rubricHits
        self.conceptRatings = conceptRatings
        self.overridden = overridden
        self.disputed = disputed
        self.flag = flag
    }
}

public enum SessionMode: String, Codable, Sendable, Hashable, CaseIterable { case daily, sprint, maintenance }

public struct SessionRecord: Identifiable, Codable, Sendable, Hashable {
    public var id: UUID
    public var mode: SessionMode
    public var startedAt: Date
    public var endedAt: Date?
    public var activeMinutes: Double
    public var questionIds: [String]
    public var completed: Bool

    public init(id: UUID, mode: SessionMode, startedAt: Date, endedAt: Date? = nil,
                activeMinutes: Double, questionIds: [String], completed: Bool) {
        self.id = id
        self.mode = mode
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeMinutes = activeMinutes
        self.questionIds = questionIds
        self.completed = completed
    }
}
