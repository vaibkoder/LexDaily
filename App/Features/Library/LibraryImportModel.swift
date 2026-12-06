import Foundation
import LexCore

/// One in-flight import: raw text (or a paged pack's passages) → E3 redaction check → E2 tag → save.
/// Owns the whole pipeline so `RedactionCheckView` and `TagSourceView` share one source of truth.
@Observable final class LibraryImportModel {
    private enum Content {
        case freeText(String)
        case paged([Passage])
    }

    let sourceId: String
    let fileName: String?
    let previewSubtitle: String
    private let aliases: [AliasEntry]
    private var content: Content

    // E3 — redaction check
    var extraTerms: [String] = []
    var keepOriginal: Set<String> = []
    var pendingHighRisk: Replacement?
    var newTermText: String = ""

    // E2 — tag a source
    var title: String
    var shortName: String
    var type: SourceType = .precedent
    var domains: Set<String> = []
    var jurisdiction: String = "SG"
    /// Invariant 2: a required, deliberate choice — starts unset and Save stays disabled until picked.
    var asAt: Date?
    var licenceNote: String = ""
    var clientDerived = false
    var firmPolicyAcknowledged = false

    private init(sourceId: String, content: Content, fileName: String?, previewSubtitle: String,
                aliases: [AliasEntry], suggestedTitle: String) {
        self.sourceId = sourceId
        self.content = content
        self.fileName = fileName
        self.previewSubtitle = previewSubtitle
        self.aliases = aliases
        self.title = suggestedTitle
        self.shortName = suggestedTitle
    }

    convenience init(rawText: String, fileName: String?, aliases: [AliasEntry]) {
        let title = fileName.map { ($0 as NSString).deletingPathExtension } ?? "Pasted text"
        self.init(sourceId: UUID().uuidString, content: .freeText(rawText), fileName: fileName,
                 previewSubtitle: "\(rawText.wordCount) words", aliases: aliases, suggestedTitle: title)
    }

    /// `sourceId` must be the id the pack was ingested under, so every passage id (`<sourceId>#p-N`)
    /// matches the saved source.
    convenience init(sourceId: String, pagedPassages: [Passage], fileName: String?, aliases: [AliasEntry]) {
        let title = fileName.map { ($0 as NSString).deletingPathExtension } ?? "Imported pages"
        self.init(sourceId: sourceId, content: .paged(pagedPassages), fileName: fileName,
                 previewSubtitle: "\(pagedPassages.count) pages", aliases: aliases, suggestedTitle: title)
    }

    /// A demo import used only for `-screen E2`/`E3` jumps (architecture §14): no real file, just text
    /// chosen to exercise every redaction kind and an old `asAt` so the staleness `WarnBox` shows too.
    static func demo(aliases: [AliasEntry], now: Date) -> LibraryImportModel {
        let text = """
        This Limitation of Liability clause is drafted for Acme Holdings. Contact John Tan at \
        john.tan@acmeholdings.sg or +65 9123 4567 (NRIC S1234567D) with questions. The aggregate \
        liability cap under this clause is S$250,000.
        """
        // With no saved aliases yet, a demo-only alias shows E3's locked alias row (never persisted as an alias).
        let demoAliases = aliases.isEmpty ? [AliasEntry(realName: "John Tan", placeholder: "[PERSON A]")] : aliases
        let model = LibraryImportModel(rawText: text, fileName: "LoL-clause-draft.docx", aliases: demoAliases)
        model.extraTerms = ["Acme Holdings"]
        model.title = "SaaS LoL clause — draft"
        model.shortName = "LoL clause draft"
        model.domains = ["Contract"]
        model.asAt = now.addingTimeInterval(-6 * 365 * 86_400)   // 6 years old: shows the staleness WarnBox
        return model
    }

    // MARK: - Redaction (E3)

    /// Invariant 5: alias replacements are locked on. Whatever is in `keepOriginal`, an alias's real
    /// name (in any casing) is never passed through as kept.
    private var effectiveKeepOriginal: Set<String> {
        let aliasNames = Set(aliases.map { $0.realName.lowercased() })
        return keepOriginal.filter { !aliasNames.contains($0.lowercased()) }
    }

    private func redact(_ text: String) -> RedactionResult {
        Redactor.redact(text, aliases: aliases, extraTerms: extraTerms, keepOriginal: effectiveKeepOriginal)
    }

    /// The whole document's text, joined for a single diff view (paged packs join their pages).
    private var previewText: String {
        switch content {
        case .freeText(let t): t
        case .paged(let passages): passages.map(\.text).joined(separator: "\n\n")
        }
    }

    var replacements: [Replacement] { redact(previewText).replacements }

    func isKeptOriginal(_ r: Replacement) -> Bool { r.kind != .alias && keepOriginal.contains(r.original) }

    /// High-risk kinds need the red confirmation (`pendingHighRisk`) before the original is kept;
    /// everything else keeps immediately.
    func requestKeepOriginal(_ r: Replacement) {
        guard r.kind != .alias else { return }   // invariant 5: aliases are always applied
        if r.kind.isHighRisk {
            pendingHighRisk = r
        } else {
            keepOriginal.insert(r.original)
        }
    }

    func confirmKeepOriginal() {
        guard let r = pendingHighRisk, r.kind != .alias else { return }
        keepOriginal.insert(r.original)
        pendingHighRisk = nil
    }

    func cancelKeepOriginal() { pendingHighRisk = nil }

    func reRedact(_ r: Replacement) { keepOriginal.remove(r.original) }

    func addTerm() {
        let t = newTermText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        extraTerms.append(t)
        newTermText = ""
    }

    // MARK: - Tag + save (E2)

    var ageYears: Int {
        guard let asAt else { return 0 }
        return Calendar.current.dateComponents([.year], from: asAt, to: Date()).year ?? 0
    }
    var isOld: Bool { ageYears >= 5 }

    var firmPolicyRequired: Bool { type == .precedent }

    var canSave: Bool {
        guard !title.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        guard !shortName.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        guard asAt != nil else { return false }   // invariant 2: as-at is a required choice
        guard !clientDerived else { return false }   // invariant 3: executed client documents can't be saved
        if firmPolicyRequired, !firmPolicyAcknowledged { return false }
        return true
    }

    /// Final, fully-redacted passages, ready for `SourceRepository.add`.
    func finalPassages() -> [Passage] {
        switch content {
        case .freeText(let t):
            let redacted = redact(t).redacted.value
            return Ingest.chunk(redacted, sourceId: sourceId, style: nil)
        case .paged(let passages):
            return passages.map { p in
                Passage(id: p.id, sourceId: sourceId, locator: p.locator, text: redact(p.text).redacted.value)
            }
        }
    }

    /// Title and short name are user-typed (or from the file name), so they go through the same
    /// alias/redaction pass as the body before they're stored (invariants 3 and 5).
    func makeSource(now: Date) -> Source? {
        guard let asAt else { return nil }
        let safeTitle = redact(title.trimmingCharacters(in: .whitespaces)).redacted.value
        let safeShortName = redact(shortName.trimmingCharacters(in: .whitespaces)).redacted.value
        let safeLicence = redact(licenceNote).redacted.value
        return Source(id: sourceId, title: safeTitle, shortName: safeShortName, type: type,
              jurisdiction: jurisdiction, asAt: asAt, domains: Array(domains), licenceNote: safeLicence,
              clientDerived: clientDerived, currencyWarning: isOld ? "This source is \(ageYears) years old." : nil, addedAt: now)
    }
}

/// Reference identity: each model is one in-flight import session, so `===` is the right equality for
/// driving `.navigationDestination(item:)`.
extension LibraryImportModel: Hashable {
    static func == (lhs: LibraryImportModel, rhs: LibraryImportModel) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
