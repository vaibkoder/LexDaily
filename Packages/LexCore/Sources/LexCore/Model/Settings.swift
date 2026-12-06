import Foundation

/// The external AI processor the user has chosen (ADR-0003). Anthropic is the default; DeepSeek is opt-in.
public enum AIProvider: String, Codable, Sendable, Hashable, CaseIterable {
    case anthropic, deepseek

    public var displayName: String {
        switch self {
        case .anthropic: "Anthropic"
        case .deepseek: "DeepSeek"
        }
    }
}

/// Valid for 30 days (AIGate checks), and only for the provider it names: switching provider needs a
/// fresh acknowledgement (ADR-0003). `provider == nil` is a pre-ADR-0003 record, i.e. Anthropic.
public struct Acknowledgement: Codable, Sendable, Hashable {
    public var acknowledgedAt: Date
    public var version: Int
    public var provider: AIProvider?

    public init(acknowledgedAt: Date, version: Int, provider: AIProvider? = .anthropic) {
        self.acknowledgedAt = acknowledgedAt
        self.version = version
        self.provider = provider
    }

    public var effectiveProvider: AIProvider { provider ?? .anthropic }
}

public struct Sprint: Codable, Sendable, Hashable {
    public var domain: String        // area key
    public var topics: [String]
    public var until: Date
    public var label: String

    public init(domain: String, topics: [String] = [], until: Date, label: String) {
        self.domain = domain
        self.topics = topics
        self.until = until
        self.label = label
    }
}

public struct AppSettings: Codable, Sendable, Hashable {
    public var areas: [String]
    public var customAreas: [String]
    public var weeklyTargetDays: Int              // A3: 3 / 5 / 7
    public var reminderHour: Int?
    public var reminderMinute: Int?
    public var weeklyDebrief: DebriefCadence?     // nil = off
    public var jurisdiction: String
    public var dealModeUntil: Date?
    public var sprint: Sprint?
    public var includeInICloudBackup: Bool
    public var onboarded: Bool
    /// nil = Anthropic (settings written before ADR-0003). Read through `provider`.
    public var aiProvider: AIProvider?

    public var provider: AIProvider { aiProvider ?? .anthropic }

    public init(areas: [String] = Taxonomy.defaultAreaKeys, customAreas: [String] = [],
                weeklyTargetDays: Int = 5,
                reminderHour: Int? = 8, reminderMinute: Int? = 15,
                weeklyDebrief: DebriefCadence? = DebriefCadence(weekday: 6, hour: 17, minute: 30),
                jurisdiction: String = "SG", dealModeUntil: Date? = nil, sprint: Sprint? = nil,
                includeInICloudBackup: Bool = false, onboarded: Bool = false, aiProvider: AIProvider? = nil) {
        self.areas = areas
        self.customAreas = customAreas
        self.weeklyTargetDays = weeklyTargetDays
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.weeklyDebrief = weeklyDebrief
        self.jurisdiction = jurisdiction
        self.dealModeUntil = dealModeUntil
        self.sprint = sprint
        self.includeInICloudBackup = includeInICloudBackup
        self.onboarded = onboarded
        self.aiProvider = aiProvider
    }
}

public enum QuestKind: String, Codable, Sendable, Hashable, CaseIterable {
    case sessions, refreshFading = "refresh-fading", logNugget = "log-nugget", debrief, newConcept = "new-concept"
}

public struct Quest: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var kind: QuestKind
    public var target: Int
    public var progress: Int

    public init(id: String, kind: QuestKind, target: Int, progress: Int) {
        self.id = id
        self.kind = kind
        self.target = target
        self.progress = progress
    }
}

public struct QuestState: Codable, Sendable, Hashable {
    public var weekStart: Date
    public var quests: [Quest]
    public var freezesBanked: Int
    public var frozenWeeks: [Date]
    public var pausedWeeks: [Date]
    public var bankedForWeek: Date?

    public init(weekStart: Date, quests: [Quest], freezesBanked: Int = 0,
                frozenWeeks: [Date] = [], pausedWeeks: [Date] = [], bankedForWeek: Date? = nil) {
        self.weekStart = weekStart
        self.quests = quests
        self.freezesBanked = freezesBanked
        self.frozenWeeks = frozenWeeks
        self.pausedWeeks = pausedWeeks
        self.bankedForWeek = bankedForWeek
    }
}
