import Foundation
import LexCore

/// F2's law × practice freshness grid. Rows are laws (concept domains); columns are ≤ 5 short
/// practice buckets, derived by keyword from a concept's free-text practice tags (the seed bank's
/// `practice_context` strings are one-per-question, so they're too fine-grained to be columns).
/// Only `.active` concepts count: stale material is paused, never shown as fresh (invariant 2).
struct MeFreshnessGrid {
    var laws: [String] = []
    var buckets: [MePracticeBucket] = []
    var cells: [MeMapCell] = []

    func cell(law: String, bucket: MePracticeBucket) -> MeMapCell? {
        cells.first { $0.law == law && $0.bucket == bucket }
    }

    static func build(concepts: [Concept], states: [String: ConceptState], now: Date) -> MeFreshnessGrid {
        let scheduler = FSRSScheduler()
        var laws: [String] = []
        var groups: [String: [Concept]] = [:]   // "law\u{1}bucket" -> concepts
        var present = Set<MePracticeBucket>()

        for concept in concepts where concept.status == .active {
            let bucket = MePracticeBucket.classify(concept.practiceTags)
            if !laws.contains(concept.domain) { laws.append(concept.domain) }
            present.insert(bucket)
            groups["\(concept.domain)\u{1}\(bucket.rawValue)", default: []].append(concept)
        }

        var cells: [MeMapCell] = []
        for law in laws {
            for bucket in MePracticeBucket.allCases {
                guard let group = groups["\(law)\u{1}\(bucket.rawValue)"] else { continue }
                let rs = group.compactMap { c in states[c.id].flatMap { scheduler.retrievability($0, at: now) } }
                let freshness = rs.isEmpty ? nil : rs.reduce(0, +) / Double(rs.count)
                cells.append(MeMapCell(law: law, bucket: bucket, freshness: freshness, conceptIds: group.map(\.id)))
            }
        }
        return MeFreshnessGrid(laws: laws.sorted(),
                               buckets: MePracticeBucket.allCases.filter(present.contains),
                               cells: cells)
    }
}

/// One grid cell: a (law, practice bucket) pair and its average retrievability.
struct MeMapCell: Hashable, Identifiable {
    var law: String
    var bucket: MePracticeBucket
    /// Mean retrievability of the reviewed concepts; nil when none has been reviewed yet.
    var freshness: Double?
    var conceptIds: [String]

    var id: String { "\(law)|\(bucket.rawValue)" }

    /// 0...100, or nil when nothing in the cell has been reviewed.
    var percent: Int? { freshness.map { Int(($0 * 100).rounded()) } }

    var level: MeFreshnessLevel {
        guard let percent else { return .new }
        switch percent {
        case 90...: return .fresh
        case 70..<90: return .fading
        default: return .rusty
        }
    }
}

/// Architecture §11's thresholds: fresh R ≥ 0.9 · fading 0.7–0.9 · rusty < 0.7.
enum MeFreshnessLevel {
    case fresh, fading, rusty, new

    var word: String {
        switch self {
        case .fresh: return "fresh"
        case .fading: return "fading"
        case .rusty: return "rusty"
        case .new: return "not reviewed yet"
        }
    }
}

/// Short practice columns. `classify` checks the buckets in declaration order and takes the first
/// keyword hit, so the more specific buckets (incidents, corporate) win over the broad ones.
enum MePracticeBucket: String, CaseIterable, Hashable {
    case disputes, corporate, consumer, commercial, other

    /// The column label on a tile (fits a fifth of a phone's width).
    var shortName: String {
        switch self {
        case .disputes: return "Disputes"
        case .corporate: return "Corporate"
        case .consumer: return "Consumer"
        case .commercial: return "Commercial"
        case .other: return "Other"
        }
    }

    /// The full name, for the tile sheet's header and VoiceOver.
    var fullName: String {
        switch self {
        case .disputes: return "Incidents & disputes"
        case .corporate: return "Corporate & group"
        case .consumer: return "Consumer & marketing"
        case .commercial: return "Commercial & outsourcing"
        case .other: return "Other work"
        }
    }

    private var keywords: [String] {
        switch self {
        case .disputes:
            return ["incident", "breach", "dispute", "dsar", "access request", "enforcement", "infringement",
                    "opposition", "demand letter", "pleading", "pre-action", "fraud", "squatting", "grey-market",
                    "litigation", "complaint", "investigation"]
        case .corporate:
            return ["m&a", "asset purchase", "investment", "jv", "joint venture", "group", "restructuring",
                    "retrenchment", "board", "start-up", "employ", "hr/", "compliance", "polic", "records",
                    "dpo", "data room", "governance"]
        case .consumer:
            return ["consumer", "marketing", "e-commerce", "retail", "loyalty", "campaign", "crm",
                    "product launch", "privacy notice", "privacy-notice", "subscription"]
        case .commercial:
            return ["procure", "outsourc", "saas", "vendor", "supplier", "cloud", "licens", "distribut",
                    "partner", "trading", "sourcing", "development agreement", "platform", "shared services",
                    "data-sharing", "collaboration", "sales", "contract"]
        case .other:
            return []
        }
    }

    static func classify(_ practiceTags: [String]) -> MePracticeBucket {
        let text = practiceTags.joined(separator: " ").lowercased()
        return allCases.first { bucket in bucket.keywords.contains { text.contains($0) } } ?? .other
    }
}
