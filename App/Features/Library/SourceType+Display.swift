import LexCore

// L1 — display strings for `SourceType` (screens.md E1's "BOOK/ACT/REG/GUIDE/NOTES" tag scheme, extended
// to cover every case in the contract).
extension SourceType {
    /// The short `SourceRow` type tag.
    var libraryTag: String {
        switch self {
        case .precedent: "PRECEDENT"
        case .textbook: "BOOK"
        case .statute: "ACT"
        case .guidance: "GUIDE"
        case .caseNote: "CASE"
        case .clientAlert: "ALERT"
        case .ownNotes: "NOTES"
        }
    }

    /// The E2 picker label.
    var libraryLabel: String {
        switch self {
        case .precedent: "Precedent / template"
        case .textbook: "Textbook"
        case .statute: "Statute / regulation"
        case .guidance: "Guidance"
        case .caseNote: "Case note"
        case .clientAlert: "Client alert"
        case .ownNotes: "Own notes"
        }
    }
}
