import Foundation
import LexCore

/// The 30-day acknowledgement's display state (invariant 3, scope row 19), shared by `AckBanner`
/// and Settings' acknowledgement section.
enum AcknowledgementStatus: Equatable {
    case missing
    case valid(daysLeft: Int)
    case expiringSoon(daysLeft: Int)   // ≤ 3 days left
    case lapsed(daysAgo: Int)

    static func compute(ack: Acknowledgement?, now: Date) -> AcknowledgementStatus {
        guard let ack else { return .missing }
        let expiry = ack.acknowledgedAt.addingTimeInterval(30 * 86_400)
        let secondsLeft = expiry.timeIntervalSince(now)
        if secondsLeft <= 0 {
            return .lapsed(daysAgo: Int((-secondsLeft / 86_400).rounded(.up)))
        }
        let daysLeft = Int((secondsLeft / 86_400).rounded(.up))
        return daysLeft <= 3 ? .expiringSoon(daysLeft: daysLeft) : .valid(daysLeft: daysLeft)
    }

    /// Whether `AckBanner` should show anything at all.
    var needsWarning: Bool {
        if case .valid = self { return false }
        return true
    }

    var message: String {
        switch self {
        case .missing:
            return "You haven't acknowledged the 30-day terms yet. Uploads and AI grading are paused until you do."
        case .valid(let days):
            return "Your acknowledgement is valid for \(days) more day\(days == 1 ? "" : "s")."
        case .expiringSoon(let days):
            return "Your acknowledgement expires in \(days) day\(days == 1 ? "" : "s")."
        case .lapsed(let days):
            return "Your acknowledgement lapsed \(days) day\(days == 1 ? "" : "s") ago. Uploads and AI grading are paused until you renew."
        }
    }
}
