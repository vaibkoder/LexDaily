import Foundation
import LexCore

/// C2 New knowhow: owns the whole capture form, so `NuggetFormView` is just layout. It lives on
/// `KnowhowHome` as the in-memory draft — never written to disk (invariant 3: unredacted text).
///
/// `tags.dealType` deliberately stores C1's filter category (Negotiation / Drafting / Market —
/// screens.md's "practice area" pills), not a deal's legal type: `NuggetTags` (architecture §5.1) has
/// no dedicated category field, and a nugget concept's `domain` (§5.5 Generator) is exempt from the
/// area filter regardless of its value (§10), so reusing the field this way is harmless and keeps the
/// contract frozen. `tags.clauseFamily` holds the real clause family and doubles as the concept topic.
@Observable final class NuggetFormModel {
    static let categories = ["Negotiation", "Drafting", "Market"]
    static let failureMessage = "Couldn\u{2019}t save. Your note is still here \u{2014} try again."

    private let aliases: [AliasEntry]

    /// The one required field, "What do you want to remember?" → `Nugget.whatWorked`.
    var note = ""
    // "Add details" — all optional.
    var matterId: String?
    var category: String?
    var clauseFamily = ""
    var context = ""        // → whatHappened
    var caveats = ""        // "When might this not apply?"
    var wording = ""        // exact wording
    var sourceNote = ""     // where it came from

    // The anonymisation switches. "Replace names" isn't one of these: the alias list is ALWAYS
    // applied (README invariant 5), so it's rendered as a locked row, not a toggle.
    var amountsToRanges = true
    var datesToMonths = false
    var hideSector = false

    var showDetails = false
    var showAnonymise = false
    var isSaving = false
    /// Set only when `nuggets.add` threw; cleared on the next attempt.
    var saveError: String?
    /// ✕ with text asks "Keep draft / Discard note".
    var isConfirmingClose = false
    /// Focus the main field when the sheet appears (off for some DEBUG `-screen` states).
    var focusOnAppear = true

    init(aliases: [AliasEntry]) {
        self.aliases = aliases
    }

    private var freeText: [String] { [note, clauseFamily, context, caveats, wording, sourceNote] }

    /// Any typed character — drives the close confirmation and `interactiveDismissDisabled`.
    var hasText: Bool { freeText.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }

    var canSave: Bool { !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving }

    /// How many optional details are filled in, for the collapsed "Add details" row.
    var detailCount: Int {
        [clauseFamily, context, caveats, wording, sourceNote].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
            + (matterId == nil ? 0 : 1) + (category == nil ? 0 : 1)
    }

    private var options: AnonymisationOptions {
        AnonymisationOptions(namesToPlaceholders: true, amountsToRanges: amountsToRanges,
                             datesToMonths: datesToMonths, hideSector: hideSector)
    }

    private func anonymise(_ text: String) -> RedactionResult {
        Anonymiser.apply(text, options: options, aliases: aliases)
    }

    /// Every replacement across all free-text fields — the live "what will be anonymised" diff.
    var previewReplacements: [Replacement] { freeText.flatMap { anonymise($0).replacements } }

    /// Short words for the compact anonymisation row.
    var anonymiseSummary: String {
        var parts = ["names"]
        if amountsToRanges { parts.append("amounts") }
        if datesToMonths { parts.append("dates") }
        if hideSector { parts.append("sector") }
        return ListFormatter.localizedString(byJoining: parts)
    }

    /// Every field goes through the same alias/anonymisation pass before it's stored (invariants 3 and 5).
    func makeNugget(now: Date) -> Nugget {
        func clean(_ s: String) -> String? {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : anonymise(t).redacted.value
        }
        let tags = NuggetTags(dealType: category, clauseFamily: clean(clauseFamily))
        return Nugget(id: UUID().uuidString, matterId: matterId,
                      whatHappened: clean(context) ?? "", whatWorked: clean(note) ?? "",
                      wording: clean(wording), caveats: clean(caveats), sourceNote: clean(sourceNote),
                      tags: tags, anonymisation: options, createdAt: now)
    }

    /// The only save path (the Save button and the DEBUG `-screen` states both call it). Returns the
    /// nugget only when `nuggets.add` returned; on a throw every character stays and the error shows.
    func save(to repo: NuggetRepository, now: Date) async -> Nugget? {
        guard canSave else { return nil }
        isSaving = true
        saveError = nil
        let nugget = makeNugget(now: now)
        do {
            try await repo.add(nugget)
            isSaving = false
            return nugget
        } catch {
            NSLog("[Knowhow] save failed: %@", String(describing: error))
            saveError = Self.failureMessage
            isSaving = false
            return nil
        }
    }
}

/// Reference identity: each model is one in-flight form.
extension NuggetFormModel: Identifiable, Hashable {
    var id: ObjectIdentifier { ObjectIdentifier(self) }
    static func == (lhs: NuggetFormModel, rhs: NuggetFormModel) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
