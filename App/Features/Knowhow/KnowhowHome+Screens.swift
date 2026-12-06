import SwiftUI
import LexCore

// DEBUG `-screen C2…`/`C3…` jumps (architecture §14). Automated screenshots can't tap, so these drive the real
// paths programmatically: `C2:fail` and `C2:saved` call the same `save(_:)` as the Save button.
//
//   C2           empty form            C2:typed     one sentence, details collapsed
//   C2:keyboard  typed + focused       C2:details   details expanded, detailed entry
//   C2:preview   redaction diff open   C2:fail      save attempted and failed (with -failNuggetSave)
//   C2:saved     saved for real        C2:draft     ✕ with text → keep/discard dialog
//   C3 / C3:none / C3:inspect / C3:edit (the last two are handled in NuggetQuestionsView)
extension KnowhowHome {
    static let demoSentence = "Offer a 12-month fee cap before they ask \u{2014} it anchors the whole liability discussion."

    func handleScreenJump() async {
        guard LaunchArgs.isScreen("C2", "C3") else { return }
        if LaunchArgs.isScreen("C2") {
            await jumpToForm(state: LaunchArgs.screen?.state)
            return
        }
        if LaunchArgs.screen?.state == "none" {
            questionsTarget = NuggetQuestionsTarget(nugget: Self.demoEmptyNugget(now: services.clock.now), forceNone: true)
        } else if let existing = nuggets.first {
            questionsTarget = NuggetQuestionsTarget(nugget: existing)
        } else {
            questionsTarget = NuggetQuestionsTarget(nugget: Self.demoEmptyNugget(now: services.clock.now))
        }
    }

    private func jumpToForm(state: String?) async {
        let model: NuggetFormModel
        switch state {
        case "preview":
            model = .demo(aliases: aliases, matterId: nil)
            model.showAnonymise = true
        case "details":
            model = .demo(aliases: aliases, matterId: matters.first?.id)
            model.showDetails = true
        case "typed", "keyboard", "fail", "saved", "draft":
            model = NuggetFormModel(aliases: aliases)
            model.note = Self.demoSentence
        default:
            model = NuggetFormModel(aliases: aliases)
        }
        // Real use focuses the main field on appear; the layout shots keep the keyboard down.
        model.focusOnAppear = state == "keyboard"
        draft = model
        presentedForm = model

        guard ["fail", "saved", "draft"].contains(state ?? "") else { return }
        try? await Task.sleep(for: .milliseconds(900))
        switch state {
        case "draft": model.isConfirmingClose = true
        default: await save(model)   // `fail` needs -failNuggetSave; otherwise it really saves
        }
        ScreenReady.log(["C2"])
    }

    /// A nugget too thin for the wall to pass anything — `-screen C3:none`'s honest empty state.
    private static func demoEmptyNugget(now: Date) -> Nugget {
        Nugget(id: "demo-empty", whatHappened: "Short note.", whatWorked: "Nothing much.",
               tags: NuggetTags(), anonymisation: AnonymisationOptions(), createdAt: now)
    }
}

extension NuggetFormModel {
    /// A form pre-filled with text that exercises every redaction kind and every detail field
    /// (`-screen C2:preview` / `C2:details`).
    static func demo(aliases: [AliasEntry], matterId: String?) -> NuggetFormModel {
        let model = NuggetFormModel(aliases: aliases)
        model.note = "Anchoring on 12 months' fees up front, with a carve-out only for wilful misconduct, "
            + "gave the other side a clean number to react to instead of re-opening the whole structure."
        model.matterId = matterId
        model.category = "Negotiation"
        model.clauseFamily = "Limitation of liability cap"
        model.context = "Acme Holdings pushed for an uncapped indemnity; John Tan (john.tan@acmeholdings.sg, "
            + "+65 9123 4567) came back on 12 September 2026 asking for S$2,400,000 as the ceiling instead."
        model.caveats = "Only tried on SG-law SaaS deals; a regulated customer may insist on uncapped data-breach liability."
        model.wording = "Each party's liability is capped at the fees paid in the 12 months before the claim arose."
        model.sourceNote = "Partner's mark-up on the 2025 SaaS precedent."
        return model
    }
}
