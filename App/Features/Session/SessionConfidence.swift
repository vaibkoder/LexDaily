import LexCore

/// Confidence-pill ordering/labels shared by `RecallView` and `DistinguishView`
/// (screens.md B2/B3: "Sure / Think so / Guessing", confidence picked before the reveal/MCQ).
enum SessionConfidence {
    static let all: [Confidence] = [.sure, .thinkSo, .guessing]

    static func label(_ c: Confidence) -> String {
        switch c {
        case .sure: return "Sure"
        case .thinkSo: return "Think so"
        case .guessing: return "Guessing"
        }
    }
}
