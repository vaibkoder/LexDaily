import Foundation
import Observation
import LexCore

enum VetFilter: String, CaseIterable, Identifiable {
    case all = "All", notVetted = "Not vetted", approve = "Approved", tweak = "Needs tweak", reject = "Rejected"
    var id: String { rawValue }

    var icon: String? {
        switch self {
        case .all: nil
        case .notVetted: "circle.dashed"
        case .approve: VetVerdict.approve.vetIcon
        case .tweak: VetVerdict.tweak.vetIcon
        case .reject: VetVerdict.reject.vetIcon
        }
    }

    func matches(_ verdict: VetVerdict?) -> Bool {
        switch self {
        case .all: true
        case .notVetted: verdict == nil
        case .approve: verdict == .approve
        case .tweak: verdict == .tweak
        case .reject: verdict == .reject
        }
    }
}

/// `origin == nil` is a seed. Question-from-nugget and generated questions both count as "Generated".
enum VetOriginFilter: String, CaseIterable, Identifiable {
    case any = "Any origin", seed = "Seed", generated = "Generated"
    var id: String { rawValue }

    func matches(_ origin: QuestionOrigin?) -> Bool {
        let isSeed: Bool
        switch origin {
        case nil, .seed?: isSeed = true
        default: isSeed = false
        }
        switch self {
        case .any: return true
        case .seed: return isSeed
        case .generated: return !isSeed
        }
    }
}

/// The vetting list's state: every question in the bank (retired ones too, tagged) beside its verdict.
@MainActor @Observable final class VetHomeModel {
    private(set) var questions: [Question] = []
    private(set) var records: [String: VetRecord] = [:]
    private(set) var loaded = false
    var filter: VetFilter = .all
    var originFilter: VetOriginFilter = .any
    private(set) var exportURL: URL?
    private(set) var exportError: String?

    var vettedCount: Int { questions.filter { records[$0.id] != nil }.count }

    var visible: [Question] {
        questions.filter { filter.matches(records[$0.id]?.verdict) && originFilter.matches($0.origin) }
    }

    func count(for filter: VetFilter) -> Int {
        questions.filter { filter.matches(records[$0.id]?.verdict) }.count
    }

    func load(repos: Repositories, now: Date) async {
        let all = await repos.questions.all().sorted { $0.id < $1.id }
        let recs = await repos.vetting.all()
        questions = all
        records = Dictionary(recs.map { ($0.questionId, $0) }, uniquingKeysWith: { _, new in new })
        loaded = true
        refreshExport(now: now)
    }

    func apply(_ record: VetRecord, now: Date) {
        records[record.questionId] = record
        refreshExport(now: now)
    }

    func remove(_ questionId: String, now: Date) {
        records[questionId] = nil
        refreshExport(now: now)
    }

    /// The next question with no verdict after `id` in bank order (wrapping), or nil when none are left.
    func nextNotVetted(after id: String) -> Question? {
        guard let i = questions.firstIndex(where: { $0.id == id }) else {
            return questions.first { records[$0.id] == nil }
        }
        let rotated = Array(questions[(i + 1)...]) + Array(questions[..<i])
        return rotated.first { records[$0.id] == nil }
    }

    /// Writes the Markdown hand-off to a temp file for the share sheet. A write failure is shown in words.
    private func refreshExport(now: Date) {
        guard !records.isEmpty else { exportURL = nil; exportError = nil; return }
        let md = VetExport.markdown(records: Array(records.values), questions: questions, generatedAt: now)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(VetExport.fileName(for: now))
        do {
            try md.write(to: url, atomically: true, encoding: .utf8)
            exportURL = url
            exportError = nil
        } catch {
            NSLog("[Vet] export write failed: %@", String(describing: error))
            exportURL = nil
            exportError = "Couldn't prepare the export file. Try again."
        }
    }
}
