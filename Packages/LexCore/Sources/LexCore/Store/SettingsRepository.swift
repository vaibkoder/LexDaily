import Foundation

/// Persists `settings.json`, `acknowledgements.json` and `quests.json`.
public actor SettingsRepository {
    private let store: FileStore
    private var current: AppSettings
    private var acks: [Acknowledgement]
    private var quests: QuestState?

    public init(store: FileStore) {
        self.store = store
        current = (try? store.read("settings.json", as: AppSettings.self)) ?? AppSettings()
        acks = (try? store.read("acknowledgements.json", as: [Acknowledgement].self)) ?? []
        quests = try? store.read("quests.json", as: QuestState.self)
    }

    public func settings() -> AppSettings { current }

    public func update(_ f: @Sendable (inout AppSettings) -> Void) {
        f(&current)
        persistSettings()
    }

    public func acknowledgements() -> [Acknowledgement] { acks }

    /// Records an acknowledgement for the provider currently selected in settings.
    public func acknowledge(at: Date) {
        acks.append(Acknowledgement(acknowledgedAt: at, version: 1, provider: current.provider))
        persistAcks()
    }

    /// The latest acknowledgement **for the selected provider** (ADR-0003); AIGate decides whether it's
    /// still within 30 days. After a provider switch this is nil until the user acknowledges again.
    public func currentAck() -> Acknowledgement? {
        acks.filter { $0.effectiveProvider == current.provider }
            .max { $0.acknowledgedAt < $1.acknowledgedAt }
    }

    public func questState() -> QuestState? { quests }

    public func setQuestState(_ q: QuestState) {
        quests = q
        persistQuests()
    }

    private func persistSettings() {
        do { try store.write("settings.json", current) }
        catch { NSLog("[Store] failed to persist settings: %@", String(describing: error)) }
    }

    private func persistAcks() {
        do { try store.write("acknowledgements.json", acks) }
        catch { NSLog("[Store] failed to persist acknowledgements: %@", String(describing: error)) }
    }

    private func persistQuests() {
        guard let quests else { return }
        do { try store.write("quests.json", quests) }
        catch { NSLog("[Store] failed to persist quest state: %@", String(describing: error)) }
    }
}
