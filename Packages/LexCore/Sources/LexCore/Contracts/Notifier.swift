import Foundation

/// App/Platform/LocalNotifier implements this (S1). Notifications show codenames only.
public protocol Notifier: Sendable {
    func requestAuthorization() async -> Bool
    func scheduleDailyReminder(hour: Int, minute: Int) async
    func scheduleWeeklyDebrief(cadence: DebriefCadence, codenames: [String]) async
    func scheduleDebrief(matterId: String, codename: String, cadence: DebriefCadence) async
    func scheduleQuietNudge(matterId: String, codename: String, afterDays: Int) async
    func cancel(prefix: String) async
}
