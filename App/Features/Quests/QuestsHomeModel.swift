import Foundation
import LexCore

/// A loaded snapshot of everything F1 renders (architecture §11, §5.5): `refreshQuests` rolls
/// the week forward and (re)computes the 3 deterministic quests every time the tab reappears,
/// same as it does at B8 (`SessionEngine.finishSession`).
struct QuestsHomeModel {
    var quests: [Quest] = []
    var freezesBanked = 0
    var weekStart = Date()

    static func load(services: AppServices) async -> QuestsHomeModel {
        let now = services.clock.now
        let calendar = services.clock.calendar
        let settings = await services.repos.settings.settings()
        let newState = ProgressMath.refreshQuests(await services.repos.settings.questState(),
                                                   sessions: await services.repos.sessions.all(),
                                                   events: await services.repos.events.all(),
                                                   nuggets: await services.repos.nuggets.all(),
                                                   matters: await services.repos.matters.matters(),
                                                   settings: settings, now: now, calendar: calendar)
        await services.repos.settings.setQuestState(newState)

        var model = QuestsHomeModel()
        model.quests = newState.quests
        model.freezesBanked = newState.freezesBanked
        model.weekStart = newState.weekStart
        return model
    }

    /// Days left before this week rolls over (weeks run Mon–Sun, Asia/Singapore).
    func daysLeft(now: Date, calendar: Calendar) -> Int {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: weekStart) else { return 0 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: interval.end).day ?? 0
        return max(days, 0)
    }
}
