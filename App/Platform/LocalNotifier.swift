import Foundation
import UserNotifications
import LexCore

/// Local notifications (architecture §12). AppServices retains the one instance; LexDailyApp installs it as
/// `UNUserNotificationCenter.current().delegate`. Copy shows codenames only.
/// W0c wrote the minimal real parts (authorization, cancel, tap routing); S1 owns this file.
final class LocalNotifier: NSObject, UNUserNotificationCenterDelegate, Notifier {
    private let onRoute: @MainActor (AppRoute) -> Void

    init(onRoute: @escaping @MainActor (AppRoute) -> Void) {
        self.onRoute = onRoute
        super.init()
    }

    // MARK: Notifier

    nonisolated func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            NSLog("[Notify] authorization failed: %@", String(describing: error))
            return false
        }
    }

    nonisolated func scheduleDailyReminder(hour: Int, minute: Int) async {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        await add(id: "daily", title: "Fifteen minutes for your law",
                  body: "Today's session is ready when you are.", trigger: trigger)
    }

    nonisolated func scheduleWeeklyDebrief(cadence: DebriefCadence, codenames: [String]) async {
        var comps = DateComponents()
        comps.weekday = cadence.weekday
        comps.hour = cadence.hour
        comps.minute = cadence.minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        await add(id: "debrief.weekly", title: "Matter debrief",
                  body: Self.debriefBody(codenames), trigger: trigger)
    }

    nonisolated func scheduleDebrief(matterId: String, codename: String, cadence: DebriefCadence) async {
        var comps = DateComponents()
        comps.weekday = cadence.weekday
        comps.hour = cadence.hour
        comps.minute = cadence.minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        await add(id: "debrief.\(matterId).cadence", title: "Matter debrief",
                  body: "Talk through \(codename).", trigger: trigger)
    }

    nonisolated func scheduleQuietNudge(matterId: String, codename: String, afterDays: Int) async {
        let seconds = TimeInterval(max(afterDays, 1)) * 86_400
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        await add(id: "debrief.\(matterId).quiet", title: "Matter debrief",
                  body: "It's been a while since you talked through \(codename).", trigger: trigger)
    }

    nonisolated func cancel(prefix: String) async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    nonisolated private func add(id: String, title: String, body: String, trigger: UNNotificationTrigger) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            NSLog("[Notify] schedule failed id=%@: %@", id, String(describing: error))
        }
    }

    /// Codenames only (invariant 5), and never guilt copy.
    nonisolated private static func debriefBody(_ codenames: [String]) -> String {
        guard !codenames.isEmpty else { return "Talk through your active matters." }
        if codenames.count <= 3 { return "Talk through \(codenames.joined(separator: ", "))." }
        return "Talk through \(codenames.prefix(3).joined(separator: ", ")) and \(codenames.count - 3) more."
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard let route = Self.route(forIdentifier: response.notification.request.identifier) else { return }
        await MainActor.run { onRoute(route) }
    }

    /// `daily` → learn · `debrief.weekly` → D2 · `debrief.<matterId>.cadence|quiet` → that matter.
    nonisolated static func route(forIdentifier id: String) -> AppRoute? {
        if id == "daily" { return .learn }
        if id == "debrief.weekly" { return .debrief(matterId: nil) }
        let parts = id.split(separator: ".").map(String.init)
        if parts.count == 3, parts[0] == "debrief" { return .debrief(matterId: parts[1]) }
        return nil
    }
}
