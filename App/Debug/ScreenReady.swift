import SwiftUI

/// Evidence logging for `-screen` jumps (architecture §14): `[Screen] ready <ID>[:<state>]`, once per launch.
enum ScreenReady {
    private static var logged: Set<String> = []

    /// Logs if `-screen` names one of `ids`. Call it once the screen is rendered in its named state.
    static func log(_ ids: [String]) {
        guard let screen = LaunchArgs.screen, ids.contains(screen.id), !logged.contains(screen.tag) else { return }
        logged.insert(screen.tag)
        NSLog("[Screen] ready %@", screen.tag)
    }
}

extension View {
    /// Logs `[Screen] ready <ID>[:<state>]` when this view appears and `-screen` names one of `ids`.
    /// Views that load their state asynchronously should call `ScreenReady.log` themselves instead.
    func screenReady(_ ids: String...) -> some View {
        onAppear { ScreenReady.log(ids) }
    }
}
