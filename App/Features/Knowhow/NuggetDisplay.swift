import Foundation
import LexCore

/// Small pure helpers shared between `KnowhowHome` (C1), `NuggetQuestionsView` (C3) and the practice
/// queue, so every screen describes (and grounds) the same note the same way.
enum NuggetDisplay {
    /// The concept id a nugget's practice questions are filed under (architecture §5.5 Generator/§5.1 Concept).
    static func conceptId(for nugget: Nugget) -> String { "nugget-\(nugget.id)" }

    static func sourceId(for nugget: Nugget) -> String { "nugget-source-\(nugget.id)" }

    /// The main note ("What do you want to remember?" → `whatWorked`), else the context.
    static func mainText(of nugget: Nugget) -> String {
        let main = nugget.whatWorked.trimmingCharacters(in: .whitespacesAndNewlines)
        return main.isEmpty ? nugget.whatHappened.trimmingCharacters(in: .whitespacesAndNewlines) : main
    }

    /// C1's card title: the start of the main note (the full text is on C3).
    static func title(for nugget: Nugget) -> String {
        let text = mainText(of: nugget)
        return text.count > 120 ? String(text.prefix(120)) + "\u{2026}" : text
    }

    /// The "matter + clause family" tag chips (screens.md C1: NuggetCard).
    static func tags(for nugget: Nugget, matters: [Matter]) -> [String] {
        var tags: [String] = []
        if let matter = matters.first(where: { $0.id == nugget.matterId }) {
            tags.append("Matter: \(matter.codename)")
        }
        if let family = nugget.tags.clauseFamily, !family.isEmpty { tags.append(family) }
        return tags
    }

    /// Every question filed under this nugget's concept id, removed ones included.
    static func questions(for nugget: Nugget, in questions: [Question]) -> [Question] {
        let id = conceptId(for: nugget)
        return questions.filter { $0.conceptIds?.contains(id) == true }
    }

    /// The note's passage text: the main note plus every optional field, labelled, so a question can
    /// cite the user's own limits ("When this might not apply") and source. Already anonymised.
    static func noteText(for nugget: Nugget) -> String {
        let parts: [(String, String?)] = [
            ("", nugget.whatWorked), ("Context: ", nugget.whatHappened), ("Exact wording: ", nugget.wording),
            ("When this might not apply: ", nugget.caveats), ("Source: ", nugget.sourceNote),
        ]
        return parts.compactMap { label, value in
            guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
            return label + v
        }
        .joined(separator: "\n\n")
    }

    static func passage(for nugget: Nugget) -> Passage {
        let sourceId = sourceId(for: nugget)
        return Passage(id: "\(sourceId)#note", sourceId: sourceId, locator: "\u{00B6}1", text: noteText(for: nugget))
    }

    static func source(for nugget: Nugget, now: Date) -> Source {
        Source(id: sourceId(for: nugget), title: "Practice note \u{00B7} \(dayLabel(nugget.createdAt))",
               shortName: "Your note", type: .ownNotes, asAt: nugget.createdAt, addedAt: now)
    }

    static func dayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "d MMM"
        return f.string(from: date)
    }
}
