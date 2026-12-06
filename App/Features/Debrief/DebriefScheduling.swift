import Foundation
import LexCore

// K2 — launch hook, called from RootView.task after `ready`: per-matter cadence and quiet-day nudges,
// cancelled and re-armed at every launch (architecture §12). Notification copy carries codenames only
// (README invariant 5) — `Notifier`'s implementation never mentions a real name.
enum DebriefScheduling {
    static func rearmQuietNudges(_ s: AppServices) async {
        let matters = await s.repos.matters.matters().filter(\.active)
        for matter in matters {
            // Scoped to this matter's own identifiers, so it never touches S1's "debrief.weekly".
            await s.notifier.cancel(prefix: "debrief.\(matter.id).")
            if let cadence = matter.cadence {
                await s.notifier.scheduleDebrief(matterId: matter.id, codename: matter.codename, cadence: cadence)
            }
            if let quietDays = matter.quietDays {
                await s.notifier.scheduleQuietNudge(matterId: matter.id, codename: matter.codename,
                                                    afterDays: quietDays)
            }
        }
    }

    /// After a matter is added or archived: cancel an archived matter's own nudges, re-arm every
    /// active matter's, and refresh S1's weekly debrief (its copy lists the active codenames).
    static func matterListChanged(_ s: AppServices, archivedMatterId: String? = nil) async {
        if let id = archivedMatterId {
            await s.notifier.cancel(prefix: "debrief.\(id).")
        }
        await rearmQuietNudges(s)
        await ReminderScheduling.sync(s)
    }
}
