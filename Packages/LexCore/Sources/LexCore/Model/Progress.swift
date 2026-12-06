import Foundation

// Outputs of ProgressMath.

public enum NodeState: String, Codable, Sendable, Hashable, CaseIterable { case new, fresh, fading, rusty, paused }

public struct PathNode: Codable, Sendable, Hashable {
    public var domain: String
    public var topic: String
    public var state: NodeState
    public var freshness: Double?
    public var conceptIds: [String]
    public var isCurrent: Bool

    public init(domain: String, topic: String, state: NodeState, freshness: Double? = nil,
                conceptIds: [String], isCurrent: Bool) {
        self.domain = domain
        self.topic = topic
        self.state = state
        self.freshness = freshness
        self.conceptIds = conceptIds
        self.isCurrent = isCurrent
    }
}

/// Codable is synthesised (Swift supports enums with associated values).
public enum WeekState: Codable, Sendable, Hashable {
    case hit, missed, frozen, paused, inProgress(days: Int)
}

public struct StreakSummary: Codable, Sendable, Hashable {
    public var weeks: Int
    public var target: Int
    public var daysThisWeek: Int
    public var freezesBanked: Int
    public var recentWeeks: [WeekState]

    public init(weeks: Int, target: Int, daysThisWeek: Int, freezesBanked: Int, recentWeeks: [WeekState]) {
        self.weeks = weeks
        self.target = target
        self.daysThisWeek = daysThisWeek
        self.freezesBanked = freezesBanked
        self.recentWeeks = recentWeeks
    }
}

public struct MapTile: Codable, Sendable, Hashable {
    public var law: String
    public var practice: String
    public var freshness: Double?
    public var conceptIds: [String]

    public init(law: String, practice: String, freshness: Double? = nil, conceptIds: [String]) {
        self.law = law
        self.practice = practice
        self.freshness = freshness
        self.conceptIds = conceptIds
    }
}

public struct CoverageRow: Codable, Sendable, Hashable {
    public var domain: String
    public var reviewed90d: Double
    public var neverTested: Int

    public init(domain: String, reviewed90d: Double, neverTested: Int) {
        self.domain = domain
        self.reviewed90d = reviewed90d
        self.neverTested = neverTested
    }
}
