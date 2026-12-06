import Foundation
import LexCore

/// D4 — what a debrief's transcript turned into: candidate nuggets (Keep/Edit/Drop) and to-check items,
/// extracted once via `Debriefer.extract` and never re-run.
@Observable final class DebriefNuggetsModel {
    struct Candidate: Identifiable {
        let id = UUID().uuidString
        var nugget: Nugget
        var kept = true
    }

    let matter: Matter
    let debriefId: String
    let turns: [DebriefTurn]

    var candidates: [Candidate] = []
    var toCheck: [ToCheckItem] = []
    var keepTranscript = false
    var isLoading = true
    var errorMessage: String?
    /// Set when a nugget write fails; the screen stays put so nothing the user kept is lost.
    var saveError: String?
    var showAckSheet = false
    var editingId: String?
    var editingText = ""

    init(matter: Matter, debriefId: String, turns: [DebriefTurn]) {
        self.matter = matter
        self.debriefId = debriefId
        self.turns = turns
    }

    var keptCount: Int { candidates.filter(\.kept).count }

    func load(services: AppServices) async {
        guard turns.contains(where: { $0.role == .user }) else {
            isLoading = false
            return
        }
        do {
            let (nuggets, checks) = try await Debriefer.extract(codename: matter.codename, matterId: matter.id,
                                                                 turns: turns, llm: services.ai,
                                                                 now: services.clock.now)
            candidates = nuggets.map { Candidate(nugget: $0) }
            toCheck = checks
        } catch AIError.acknowledgementLapsed {
            // The sheet's onDone (a renewed ack) retries; if it's swiped away, say why nothing happened.
            errorMessage = "Renew your 30-day acknowledgement so Lex can look for nuggets."
            showAckSheet = true
        } catch AIError.noKey {
            errorMessage = "Add your API key in Settings so Lex can look for nuggets."
        } catch {
            errorMessage = "Couldn't reach Lex to find nuggets. Check your connection and try again."
        }
        isLoading = false
    }

    func retry(services: AppServices) async {
        isLoading = true
        errorMessage = nil
        await load(services: services)
    }

    func drop(_ id: String) { setKept(id, false) }
    func keep(_ id: String) { setKept(id, true) }

    private func setKept(_ id: String, _ kept: Bool) {
        guard let i = candidates.firstIndex(where: { $0.id == id }) else { return }
        candidates[i].kept = kept
    }

    func beginEdit(_ id: String) {
        guard let c = candidates.first(where: { $0.id == id }) else { return }
        editingId = id
        editingText = c.nugget.whatHappened
    }

    /// Edited text is redacted again before it's saved (architecture §8 item 6).
    func commitEdit(services: AppServices) async {
        guard let id = editingId, let i = candidates.firstIndex(where: { $0.id == id }) else { return }
        let aliases = await services.repos.matters.aliases()
        let redacted = Redactor.redact(editingText, aliases: aliases, extraTerms: [], keepOriginal: []).redacted
        candidates[i].nugget.whatHappened = redacted.value
        candidates[i].kept = true
        editingId = nil
        editingText = ""
    }

    func cancelEdit() {
        editingId = nil
        editingText = ""
    }

    /// True only when every kept nugget reached disk. On a failed write, the nuggets already saved are
    /// dropped from the list (so "try again" can't duplicate them) and the rest stay for another attempt.
    func save(services: AppServices) async -> Bool {
        saveError = nil
        for candidate in candidates where candidate.kept {
            var nugget = candidate.nugget
            nugget.fromDebriefId = debriefId
            do {
                try await services.repos.nuggets.add(nugget)
                candidates.removeAll { $0.id == candidate.id }
            } catch {
                NSLog("[Debrief] nugget save failed: %@", String(describing: error))
                saveError = "Couldn't save your nuggets. They're still here \u{2014} try again."
                return false
            }
        }
        for item in toCheck {
            await services.repos.matters.upsertToCheck(item)
        }
        var updated = matter
        updated.lastDebriefAt = services.clock.now
        await services.repos.matters.upsert(updated)
        // Transcripts are never persisted unless kept (README invariant 5): this is the only place
        // a Debrief is written, so leaving `keepTranscript` off simply never writes one.
        if keepTranscript {
            let debrief = Debrief(id: debriefId, matterId: matter.id, turns: turns,
                                  createdAt: services.clock.now, keepTranscript: true)
            await services.repos.matters.saveDebrief(debrief)
        }
        return true
    }
}

/// Reference identity, so `navigationDestination(item:)` can drive off it like `LibraryImportModel`.
extension DebriefNuggetsModel: Hashable {
    static func == (lhs: DebriefNuggetsModel, rhs: DebriefNuggetsModel) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
