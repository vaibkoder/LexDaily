import Testing
import Foundation
@testable import LexCore

@Suite struct VetExportTests {
    private func rec(_ id: String, _ v: VetVerdict, _ note: String = "") -> VetRecord {
        VetRecord(questionId: id, verdict: v, note: note, updatedAt: TestData.monday0900)
    }

    @Test func sectionsAreOrderedSortedAndEmptyNoteOmitted() {
        let qs = Array(TestData.seedQuestions().prefix(3))
        let records = [rec(qs[2].id, .approve), rec(qs[1].id, .tweak, "Tighten the stem."), rec(qs[0].id, .tweak)]
        let md = VetExport.markdown(records: records, questions: qs, generatedAt: TestData.monday0900)

        #expect(md.hasPrefix("# LexDaily — question vetting"))
        #expect(md.contains("2026-09-28 · 3 vetted (1 approve, 2 needs tweak, 0 reject)"))
        #expect(!md.contains("## Rejected"))
        let tweak = md.range(of: "## Needs tweak")!, approved = md.range(of: "## Approved")!
        #expect(tweak.lowerBound < approved.lowerBound)
        let sortedIds = [qs[0].id, qs[1].id].sorted()
        #expect(md.range(of: "### \(sortedIds[0])")!.lowerBound < md.range(of: "### \(sortedIds[1])")!.lowerBound)
        #expect(md.contains("- **Note:** Tighten the stem."))
        #expect(md.components(separatedBy: "- **Note:**").count == 2)   // only one record has a note
    }

    @Test func missingQuestionStillAppears() {
        let md = VetExport.markdown(records: [rec("gone-01", .reject, "Wrong section.")], questions: [],
                                    generatedAt: TestData.monday0900)
        #expect(md.contains("### gone-01 — (question not found)"))
        #expect(md.contains("## Rejected"))
        #expect(md.contains("- **Note:** Wrong section."))
    }

    @Test func multiLineNoteStaysInItsBullet() {
        let md = VetExport.markdown(records: [rec("x", .tweak, "line one\nline two")], questions: [],
                                    generatedAt: TestData.monday0900)
        #expect(md.contains("- **Note:** line one\n  line two"))
        #expect(VetExport.fileName(for: TestData.monday0900) == "lexdaily-vetting-2026-09-28.md")
    }
}
