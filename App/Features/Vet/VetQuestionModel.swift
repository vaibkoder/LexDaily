import Foundation
import Observation
import LexCore

/// One question's verdict + note while it's being vetted. The note is held unredacted in memory only; on
/// save it goes through the same alias/redaction pass as everything else (invariant 3) and only the
/// redacted text is written. "Saved" is shown only once the repository write has succeeded.
@MainActor @Observable final class VetQuestionModel {
    enum Status: Equatable { case idle, saving, saved, failed(String) }

    let question: Question
    var verdict: VetVerdict?
    var draft = ""
    private(set) var status: Status = .idle
    private(set) var hasRecord = false
    private var savedVerdict: VetVerdict?
    private var savedNote = ""

    init(question: Question) { self.question = question }

    var isDirty: Bool { verdict != savedVerdict || draft != savedNote }
    var canSave: Bool { verdict != nil && status != .saving && (isDirty || !hasRecord) }

    func load(repos: Repositories) async {
        guard let record = await repos.vetting.record(for: question.id) else { return }
        verdict = record.verdict
        draft = record.note
        savedVerdict = record.verdict
        savedNote = record.note
        hasRecord = true
    }

    /// Redact → store. On failure the verdict and text stay as typed so nothing is lost.
    func save(repos: Repositories, now: Date) async -> VetRecord? {
        guard let verdict, status != .saving else { return nil }
        status = .saving
        let aliases = await repos.matters.aliases()
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = Redactor.redact(trimmed, aliases: aliases, extraTerms: [], keepOriginal: []).redacted.value
        let record = VetRecord(questionId: question.id, verdict: verdict, note: note, updatedAt: now)
        do {
            try await repos.vetting.save(record)
        } catch {
            NSLog("[Vet] save failed: %@", String(describing: error))
            status = .failed("Couldn't save this verdict. Your note is still here — try again.")
            return nil
        }
        draft = note   // show what was actually stored
        savedVerdict = verdict
        savedNote = note
        hasRecord = true
        status = .saved
        return record
    }

    /// Back to "not vetted". Returns true on success.
    func clear(repos: Repositories) async -> Bool {
        do {
            try await repos.vetting.clear(question.id)
        } catch {
            NSLog("[Vet] clear failed: %@", String(describing: error))
            status = .failed("Couldn't clear this verdict. Try again.")
            return false
        }
        verdict = nil
        draft = ""
        savedVerdict = nil
        savedNote = ""
        hasRecord = false
        status = .idle
        return true
    }
}
