import Foundation
import Observation
import LexCore

// Architecture §5.4.

nonisolated enum LexTab: String, CaseIterable { case learn, knowhow, debrief, quests, me }

/// A request to show a place in the app. RootView switches to the owning tab; the tab root pushes.
nonisolated enum AppRoute: Hashable { case learn, debrief(matterId: String?), knowhow, library, settings }   // nil matter = D2

@MainActor @Observable final class AppServices {
    let store: FileStore
    let repos: Repositories
    let ai: AIGate
    let keys: KeyStore
    /// The same retained instance is the UNUserNotificationCenter delegate (which holds it weakly).
    let notifier: LocalNotifier
    let clock: LexClock
    let isDemo: Bool

    /// RootView shows a splash until demo seeding/load finishes.
    var ready = false
    var tab: LexTab = .learn
    var route: AppRoute? = nil

    @ObservationIgnored private var bootstrapping = false

    /// `makeInner` gets the app's own SettingsRepository, so provider routing (ADR-0003) and AIGate read
    /// the same live settings.
    private init(root: URL, keys: KeyStore, makeInner: (SettingsRepository) -> LLMClient, isDemo: Bool) {
        let store = FileStore(root: root)
        if isDemo {
            do { try store.wipe() } catch { NSLog("[App] demo wipe failed: %@", String(describing: error)) }
        }
        let repos = Repositories.make(store: store,
                                      seedQuestionURLs: Self.seedQuestionURLs,
                                      seedRegistryURL: Bundle.main.url(forResource: "sources", withExtension: "json"))
        let clock = SystemClock()
        let settings = repos.settings
        self.store = store
        self.repos = repos
        self.keys = keys
        self.clock = clock
        self.isDemo = isDemo
        self.ai = AIGate(inner: LaunchArgs.noAI ? OfflineLLM() : makeInner(settings),
                         keys: keys,
                         currentAck: { await settings.currentAck() },
                         currentProvider: { await settings.settings().provider },
                         clock: clock)
        // The notifier needs a way back to `self`, which doesn't exist yet: route through a weak box.
        let box = AppServicesBox()
        self.notifier = LocalNotifier(onRoute: { route in box.services?.route = route })
        box.services = self
    }

    /// Application Support/LexDaily, the selected provider's client (ADR-0003), KeychainKeyStore, LocalNotifier.
    static func live() -> AppServices {
        let keys = KeychainKeyStore()
        return AppServices(root: supportDirectory("LexDaily"), keys: keys, makeInner: { settings in
            ProviderRouter(clients: [.anthropic: AnthropicClient(keys: keys), .deepseek: DeepSeekClient(keys: keys)],
                           currentProvider: { await settings.settings().provider })
        }, isDemo: false)
    }

    /// …/LexDaily-demo (wiped + reseeded on every launch), FakeLLM, InMemoryKeyStore("demo-not-a-key").
    static func demo() -> AppServices {
        AppServices(root: supportDirectory("LexDaily-demo"), keys: InMemoryKeyStore("demo-not-a-key"),
                    makeInner: { _ in FakeLLM() }, isDemo: true)
    }

    /// Demo: DemoData.seedAll. Both: Staleness, FileStore.setExcludedFromBackup(!settings.includeInICloudBackup). Then ready.
    func bootstrap() async {
        guard !ready, !bootstrapping else { return }
        bootstrapping = true
        if isDemo {
            await DemoData.seedAll(into: repos, now: clock.now)
        }
        if LaunchArgs.failNuggetSave { await repos.nuggets.setFailWritesForTesting(true) }
        // Invariant 2: pause concepts from superseded / out-of-horizon sources before anything is served.
        await LibraryMaintenance.applyStaleness(repos, now: clock.now)
        let settings = await repos.settings.settings()
        do {
            try store.setExcludedFromBackup(!settings.includeInICloudBackup)
        } catch {
            NSLog("[App] backup flag failed: %@", String(describing: error))
        }
        NSLog("[App] ready demo=%@", isDemo ? "yes" : "no")
        ready = true
    }

    private static var seedQuestionURLs: [URL] {
        ["pdpa", "ip", "eta"].compactMap { Bundle.main.url(forResource: $0, withExtension: "json") }
    }

    private static func supportDirectory(_ name: String) -> URL {
        URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
    }
}

/// Lets LocalNotifier's route callback reach AppServices without a retain cycle.
private final class AppServicesBox {
    weak var services: AppServices?
}
