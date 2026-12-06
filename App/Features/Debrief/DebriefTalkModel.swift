import Foundation
import LexCore

/// D3 — one in-flight debrief conversation. Owns the whole exchange so `DebriefTalkView` stays a thin
/// renderer. Every user turn is redacted (README invariant 3) before it's ever held here or sent
/// anywhere; only the matter's codename — never a real name — reaches the AI (invariant 5).
@Observable final class DebriefTalkModel {
    let matter: Matter
    let debriefId = "debrief-\(UUID().uuidString.lowercased())"
    private(set) var turns: [DebriefTurn] = []
    private(set) var startedAt: Date?
    var draft = ""
    var isRecording = false
    var showAckSheet = false
    var errorMessage: String?

    init(matter: Matter) {
        self.matter = matter
    }

    var hasUserTurn: Bool { turns.contains { $0.role == .user } }

    /// The pills row: Lex's *other* follow-ups since the last user turn — the most recent one is
    /// already showing as the last (auto-scrolled-to) bubble in the turn list, so it's dropped here to
    /// avoid repeating it.
    var pendingFollowUps: [DebriefTurn] {
        let sinceLastUser: [DebriefTurn]
        if let lastUserIndex = turns.lastIndex(where: { $0.role == .user }) {
            sinceLastUser = Array(turns[(lastUserIndex + 1)...].filter { $0.role == .lex })
        } else {
            sinceLastUser = turns.filter { $0.role == .lex }
        }
        return Array(sinceLastUser.dropLast())
    }

    /// The opening question, asked once before any user turn (architecture §5.6: D3 owns this seam).
    func start(services: AppServices) {
        guard turns.isEmpty else { return }
        startedAt = services.clock.now
        let opening = Redactor.redact("What was the hardest point this week?", aliases: [], extraTerms: [],
                                      keepOriginal: []).redacted
        turns.append(DebriefTurn(role: .lex, text: opening, at: services.clock.now))
    }

    var elapsedText: String {
        guard let startedAt else { return "0:00" }
        let seconds = max(0, Int(Date().timeIntervalSince(startedAt)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// Redact → store as a `.user` `DebriefTurn` → ask Lex for up to 2 follow-ups (§5.5, §8 item 3).
    func submit(_ text: String, services: AppServices) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let aliases = await services.repos.matters.aliases()
        let redacted = Redactor.redact(trimmed, aliases: aliases, extraTerms: [], keepOriginal: []).redacted
        turns.append(DebriefTurn(role: .user, text: redacted, at: services.clock.now))
        draft = ""
        await requestFollowUps(services: services)
    }

    private func requestFollowUps(services: AppServices) async {
        do {
            let ups = try await Debriefer.followUps(codename: matter.codename, turns: turns, llm: services.ai)
            for u in ups { turns.append(DebriefTurn(role: .lex, text: u, at: services.clock.now)) }
        } catch AIError.acknowledgementLapsed {
            showAckSheet = true
        } catch {
            // Architecture §13: decode/wall/AI failures are dropped silently — the transcript still
            // stands, just without a follow-up this round.
            NSLog("[Debrief] follow-up request failed: %@", String(describing: error))
        }
    }
}
