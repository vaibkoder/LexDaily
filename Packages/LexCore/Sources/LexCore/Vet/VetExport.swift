import Foundation

/// The vetting export: a short Markdown file of verdicts and notes, used to update the bank later.
/// Pure and deterministic. Notes were already redacted before they were stored (invariant 3).
public enum VetExport {
    /// `lexdaily-vetting-YYYY-MM-DD.md`, the date in Singapore time.
    public static func fileName(for date: Date) -> String { "lexdaily-vetting-\(dateString(date)).md" }

    public static func markdown(records: [VetRecord], questions: [Question], generatedAt: Date) -> String {
        let byId = Dictionary(questions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let counts = Dictionary(grouping: records, by: \.verdict).mapValues(\.count)

        var out = "# LexDaily — question vetting\n\n"
        let summary = [VetVerdict.approve, .tweak, .reject].map { "\(counts[$0] ?? 0) \($0.label.lowercased())" }
        out += "\(dateString(generatedAt)) · \(records.count) vetted (\(summary.joined(separator: ", ")))\n"

        for (verdict, heading) in [(VetVerdict.tweak, "Needs tweak"), (.reject, "Rejected"), (.approve, "Approved")] {
            let section = records.filter { $0.verdict == verdict }.sorted { $0.questionId < $1.questionId }
            guard !section.isEmpty else { continue }
            out += "\n## \(heading)\n"
            for record in section {
                let question = byId[record.questionId]
                out += "\n### \(record.questionId) — \(question?.topic ?? "(question not found)")\n\n"
                if let question { out += "- **Prompt:** \(oneBullet(question.prompt))\n" }
                else { out += "- **Prompt:** (question not found)\n" }
                out += "- **Verdict:** \(verdict.label)\n"
                let note = record.note.trimmingCharacters(in: .whitespacesAndNewlines)
                if !note.isEmpty { out += "- **Note:** \(oneBullet(note))\n" }
            }
        }
        return out
    }

    /// Keeps a multi-line value inside its bullet (continuation lines indented).
    private static func oneBullet(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\n", with: "\n  ")
    }

    private static func dateString(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: TimeZone(identifier: "Asia/Singapore")!).year().month().day())
    }
}
