import Foundation

/// The user's quality call on one question (the vetting queue). Recorded only: a verdict never changes
/// what's served — the exported Markdown is the hand-off, and the bank is updated from it later.
public enum VetVerdict: String, Codable, Sendable, Hashable, CaseIterable {
    case approve, tweak, reject

    public var label: String {
        switch self {
        case .approve: "Approve"
        case .tweak: "Needs tweak"
        case .reject: "Reject"
        }
    }
}

/// One vetted question. `note` is the user's typed or transcribed feedback, stored **after** the
/// redaction/alias pass (invariant 3); it may be empty.
public struct VetRecord: Identifiable, Codable, Sendable, Hashable {
    public var questionId: String
    public var verdict: VetVerdict
    public var note: String
    public var updatedAt: Date

    public var id: String { questionId }

    public init(questionId: String, verdict: VetVerdict, note: String, updatedAt: Date) {
        self.questionId = questionId
        self.verdict = verdict
        self.note = note
        self.updatedAt = updatedAt
    }
}
