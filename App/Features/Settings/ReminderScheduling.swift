import Foundation
import LexCore

// S1: launch hook, called from RootView.task after `ready` (and again whenever
// onboarding or Settings changes the relevant preferences). Demo mode never requests
// notification permission (that's `requestAuthorization`, called separately); this only
// (re)schedules using whatever permission already exists.
enum ReminderScheduling {
    static func sync(_ s: AppServices) async {
        let settings = await s.repos.settings.settings()
        let dealModeActive = settings.dealModeUntil.map { s.clock.now < $0 } ?? false

        // The daily reminder is skipped while deal mode is active.
        if !dealModeActive, let hour = settings.reminderHour, let minute = settings.reminderMinute {
            await s.notifier.scheduleDailyReminder(hour: hour, minute: minute)
        } else {
            await s.notifier.cancel(prefix: "daily")
        }

        if let cadence = settings.weeklyDebrief {
            let codenames = (await s.repos.matters.matters()).filter(\.active).map(\.codename)
            await s.notifier.scheduleWeeklyDebrief(cadence: cadence, codenames: codenames)
        } else {
            await s.notifier.cancel(prefix: "debrief.weekly")
        }
    }
}
