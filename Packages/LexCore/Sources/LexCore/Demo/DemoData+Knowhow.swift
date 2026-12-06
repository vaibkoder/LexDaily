import Foundation

extension DemoData {
    /// 4 realistic knowhow nuggets (K1 card): a LoL cap, an indemnity carve-out, a DPA audit clause,
    /// and a TSA exit fee. Text is written already anonymised (invariant 3/5) — a real "Log a nugget"
    /// always runs it through `Anonymiser.apply` first (`NuggetFormModel`); this demo file writes the
    /// post-anonymisation shape directly since no alias list exists yet at this point in `seedAll`.
    public static func seedKnowhow(_ r: Repositories, now: Date) async {
        func nugget(_ id: String, happened: String, worked: String, wording: String?,
                   category: String, clauseFamily: String, daysAgo: Int) -> Nugget {
            Nugget(id: id, whatHappened: happened, whatWorked: worked, wording: wording,
                  tags: NuggetTags(dealType: category, clauseFamily: clauseFamily),
                  anonymisation: AnonymisationOptions(), createdAt: now.addingTimeInterval(-Double(daysAgo) * 86_400))
        }

        let nuggets = [
            nugget("demo-nugget-lol-cap",
                  happened: "The counterparty pushed for an uncapped indemnity on data breaches; we held the line "
                      + "and landed the overall liability cap at 12 months' fees, with a carve-out only for wilful misconduct.",
                  worked: "Anchoring on \u{201c}12 months\u{2019} fees, no exceptions but wilful misconduct\u{201d} early "
                      + "gave the other side a clean number to react to instead of relitigating the whole structure.",
                  wording: "Each party's aggregate liability under this Agreement shall not exceed the fees paid in "
                      + "the 12 months preceding the claim, except for wilful misconduct.",
                  category: "Negotiation", clauseFamily: "Limitation of liability cap", daysAgo: 3),
            nugget("demo-nugget-indemnity-carveout",
                  happened: "[CLIENT A] wanted a broad indemnity for any IP infringement claim; we narrowed it to "
                      + "claims arising from [CLIENT A]'s own specifications, so our client isn't on the hook for "
                      + "infringement baked into the customer's design.",
                  worked: "Drafting the indemnity to track \u{201c}infringement arising from the Customer's "
                      + "Specifications\u{201d}, not \u{201c}any infringement\u{201d}, kept the IP risk where the design choice actually sat.",
                  wording: "The Customer shall indemnify the Supplier against claims that the Deliverables infringe "
                      + "a third party's intellectual property rights to the extent arising from the Customer's Specifications.",
                  category: "Drafting", clauseFamily: "IP indemnity carve-out", daysAgo: 9),
            nugget("demo-nugget-dpa-audit",
                  happened: "The customer's data protection addendum asked for an unrestricted on-site audit right "
                      + "at any time; we countered with 30 days' notice, once a year, outside peak season, at the customer's cost.",
                  worked: "Costing the audit to the requesting party is usually the fastest way to turn an "
                      + "\u{201c}any time\u{201d} audit right into a reasonable one — it self-selects for audits that actually matter.",
                  wording: nil,
                  category: "Drafting", clauseFamily: "DPA audit rights", daysAgo: 16),
            nugget("demo-nugget-tsa-exit-fee",
                  happened: "The seller's transition services agreement proposed a flat exit fee regardless of "
                      + "how early termination happened; market practice on similar carve-outs runs a tapering fee "
                      + "that halves after the first 6 months, so we pushed for that instead.",
                  worked: "Benchmarking the exit fee against the last two carve-out TSAs we'd seen gave the "
                      + "negotiation a concrete \u{201c}market\u{201d} reference point rather than arguing from principle.",
                  wording: "The Exit Fee shall reduce by 50% for any Service terminated after the sixth month of the Term.",
                  category: "Market", clauseFamily: "TSA exit fee", daysAgo: 27),
        ]
        for n in nuggets {
            try? await r.nuggets.add(n)
        }
    }
}
