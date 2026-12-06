import Foundation

/// `-screen <ID>[:<state>]`, e.g. `B5:orange` → id "B5", state "orange".
nonisolated struct LaunchScreen: Hashable, Sendable {
    let id: String
    let state: String?

    /// "B5" or "B5:orange", as logged in `[Screen] ready …`.
    var tag: String { state.map { "\(id):\($0)" } ?? id }
}

/// Where RootView sends a `-screen` jump (architecture §14).
nonisolated enum LaunchScreenTarget: Hashable, Sendable {
    case onboarding
    case tab(LexTab, route: AppRoute?)
    case hosted          // ScreenHost, full-screen (B4–B7, E4)
}

/// Debug launch arguments (architecture §14), parsed once. Ignored in Release builds.
nonisolated enum LaunchArgs {
    private struct Parsed: Sendable {
        var demo = false
        var gallery = false
        var tab: LexTab?
        var screen: LaunchScreen?
        var autoplay = false
        var noAI = false
        var failNuggetSave = false
    }

    private static let parsed: Parsed = {
        #if DEBUG
        return parse(ProcessInfo.processInfo.arguments)
        #else
        return Parsed()
        #endif
    }()

    static var demo: Bool { parsed.demo }
    static var gallery: Bool { parsed.gallery }
    static var tab: LexTab? { parsed.tab }
    static var screen: LaunchScreen? { parsed.screen }
    static var autoplay: Bool { parsed.autoplay }
    static var noAI: Bool { parsed.noAI }
    /// `-failNuggetSave`: knowhow writes fail, to show the recoverable save-failure state.
    static var failNuggetSave: Bool { parsed.failNuggetSave }

    /// True when `-screen` names one of `ids` (e.g. `LaunchArgs.isScreen("E1", "E2")`).
    static func isScreen(_ ids: String...) -> Bool {
        guard let id = screen?.id else { return false }
        return ids.contains(id)
    }

    private static func parse(_ args: [String]) -> Parsed {
        var p = Parsed()
        var i = 1   // args[0] is the executable path
        while i < args.count {
            let next = i + 1 < args.count ? args[i + 1] : nil
            switch args[i] {
            case "-demo": p.demo = true
            case "-gallery": p.gallery = true
            case "-autoplay": p.autoplay = true
            case "-noAI": p.noAI = true
            case "-failNuggetSave": p.failNuggetSave = true
            case "-tab":
                p.tab = next.flatMap { LexTab(rawValue: $0.lowercased()) }
                i += 1
            case "-screen":
                if let raw = next, !raw.isEmpty {
                    let parts = raw.split(separator: ":", maxSplits: 1).map(String.init)
                    p.screen = LaunchScreen(id: parts[0].uppercased(), state: parts.count > 1 ? parts[1] : nil)
                }
                i += 1
            default: break
            }
            i += 1
        }
        return p
    }

    /// The §14 mapping from a screen ID to where it lives.
    static func target(for screen: LaunchScreen) -> LaunchScreenTarget {
        let id = screen.id
        if id == "SET" { return .tab(.me, route: .settings) }
        if ["B4", "B5", "B6", "B7", "E4"].contains(id) { return .hosted }
        if ["E1", "E2", "E3"].contains(id) { return .tab(.me, route: .library) }
        if id == "F1" { return .tab(.quests, route: nil) }
        switch id.first {
        case "A": return .onboarding
        case "B": return .tab(.learn, route: nil)
        case "C": return .tab(.knowhow, route: nil)
        case "D": return .tab(.debrief, route: nil)
        default: return .tab(.me, route: nil)   // F2–F4 and anything unknown
        }
    }
}
