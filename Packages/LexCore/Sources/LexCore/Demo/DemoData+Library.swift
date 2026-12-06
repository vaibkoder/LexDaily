import Foundation

extension DemoData {
    /// A small, already-imported firm precedent (E1's demo library row): a 6-clause SaaS Limitation-of-
    /// Liability template, redacted and chunked exactly as a real import would be (invariant 3).
    public static func seedLibrary(_ r: Repositories, now: Date) async {
        let sourceId = "demo-saas-lol"
        let rawText = """
        1. Limitation of liability
        Subject to clause 2, the Supplier's total liability under this Agreement shall not exceed the fees paid by the Customer in the 12 months before the claim arose.

        2. Exclusions
        Nothing in this Agreement limits either party's liability for death, personal injury or fraud, or for any liability that cannot be limited under Singapore law.

        3. Indemnity
        The Customer shall indemnify the Supplier against third-party claims arising from the Customer's misuse of the Service or breach of clause 7 (Acceptable use).

        4. Consequential loss
        Neither party is liable to the other for indirect or consequential loss, including loss of profit, revenue or data, even if that party knew such loss was possible.

        5. Insurance
        The Supplier shall maintain professional indemnity insurance of at least S$1,000,000 per claim for the term of this Agreement.

        6. Survival
        This clause survives termination or expiry of this Agreement, however caused.
        """
        let aliases = await r.matters.aliases()
        let redaction = Redactor.redact(rawText, aliases: aliases, extraTerms: [], keepOriginal: [])
        let passages = Ingest.chunk(redaction.redacted.value, sourceId: sourceId, style: nil)
        let asAt = now.addingTimeInterval(-540 * 86_400)   // ~18 months old: current, not stale
        let source = Source(id: sourceId, title: "SaaS Master Agreement — Limitation of Liability (precedent)",
                            shortName: "SaaS LoL precedent", type: .precedent, jurisdiction: "SG", asAt: asAt,
                            domains: ["Contract"], licenceNote: "Firm precedent · internal use only",
                            clientDerived: false, addedAt: now)
        await r.sources.add(source, passages: passages)
    }
}
