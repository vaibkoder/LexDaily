import Foundation

extension DemoData {
    /// 3 active matters (codenames only — README invariant 5), the demo alias list, and 2 open
    /// to-check items — K2's D2 (Active matters).
    public static func seedDebrief(_ r: Repositories, now: Date) async {
        let heron = Matter(id: "matter-heron", codename: "Heron", dealType: "HMA", side: "Owner side",
                           cadence: DebriefCadence(weekday: 6, hour: 17, minute: 30), quietDays: 7,
                           lastDebriefAt: now.addingTimeInterval(-6 * 86_400), active: true)
        let kestrel = Matter(id: "matter-kestrel", codename: "Kestrel", dealType: "SaaS MSA", side: "Customer side",
                             cadence: DebriefCadence(weekday: 6, hour: 17, minute: 30), quietDays: 7,
                             lastDebriefAt: now.addingTimeInterval(-2 * 86_400), active: true)
        let wren = Matter(id: "matter-wren", codename: "Wren", dealType: "TSA", side: "Seller side",
                          cadence: nil, quietDays: 10, lastDebriefAt: nil, active: true)
        for matter in [heron, kestrel, wren] {
            await r.matters.upsert(matter)
        }

        // The real name behind the demo's redaction examples (D3:autoturn's canned turn, D4's demo
        // transcript). Device-only: never exported, never sent to the AI (invariant 5).
        await r.matters.setAliases([AliasEntry(realName: "Acme Holdings", placeholder: "[CLIENT A]")])

        await r.matters.upsertToCheck(ToCheckItem(
            id: "chk-demo-rampup", claim: "Is a two-year ramp-up normal for Asia new-builds?",
            quote: "Is a two-year ramp-up normal for Asia new-builds?", matterId: wren.id,
            createdAt: now.addingTimeInterval(-3 * 86_400), resolved: false))
        await r.matters.upsertToCheck(ToCheckItem(
            id: "chk-demo-indemnity", claim: "Whether the indemnity carve-out needs a knowledge qualifier.",
            quote: "Does the indemnity carve-out need a knowledge qualifier?", matterId: kestrel.id,
            createdAt: now.addingTimeInterval(-1 * 86_400), resolved: false))
    }
}
