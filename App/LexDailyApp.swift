import SwiftUI
import UserNotifications
import LexCore

// Architecture §6.

@main
struct LexDailyApp: App {
    @State private var services: AppServices

    init() {
        // Demo mode: the `-demo` launch argument or S1's toggle `lex.demoMode` (needs a relaunch). DEBUG only.
        #if DEBUG
        let demo = LaunchArgs.demo || UserDefaults.standard.bool(forKey: "lex.demoMode")
        #else
        let demo = false
        #endif
        let services = demo ? AppServices.demo() : AppServices.live()
        // The delegate is held weakly; AppServices retains the notifier.
        UNUserNotificationCenter.current().delegate = services.notifier
        _services = State(initialValue: services)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(services)
                .task { await services.bootstrap() }
        }
    }
}
