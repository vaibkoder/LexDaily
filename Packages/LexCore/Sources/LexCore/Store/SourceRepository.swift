import Foundation

/// Seed registry decoding is unchanged from W0b. User sources persist to `sources.json`
/// (seed sources are never written there) and passages to `passages/<sourceId>.json`.
public actor SourceRepository {
    private let store: FileStore
    private var seedSources: [Source]
    private var userSources: [Source]
    private var passageMap: [String: [Passage]]

    public init(store: FileStore, seedRegistryURL: URL?) {
        self.store = store
        seedSources = seedRegistryURL.map(Self.decodeRegistry) ?? []
        userSources = (try? store.read("sources.json", as: [Source].self)) ?? []
        var map: [String: [Passage]] = [:]
        for s in userSources {
            map[s.id] = (try? store.read("passages/\(s.id).json", as: [Passage].self)) ?? []
        }
        passageMap = map
    }

    public func sources() -> [Source] { seedSources + userSources }

    public func add(_ s: Source, passages: [Passage]) {
        userSources.removeAll { $0.id == s.id }
        userSources.append(s)
        passageMap[s.id] = passages
        persistSources()
        persistPassages(sourceId: s.id, passages)
    }

    public func update(_ s: Source) {
        guard let i = userSources.firstIndex(where: { $0.id == s.id }) else { return }
        userSources[i] = s
        persistSources()
    }

    public func passages(sourceId: String) -> [Passage] { passageMap[sourceId] ?? [] }

    public func passage(id: String) -> Passage? {
        let sourceId = id.split(separator: "#", maxSplits: 1).first.map(String.init) ?? id
        return passageMap[sourceId]?.first { $0.id == id }
    }

    /// Seed sources are read-only.
    public func remove(_ id: String) {
        userSources.removeAll { $0.id == id }
        passageMap[id] = nil
        persistSources()
        let url = store.root.appendingPathComponent("passages/\(id).json")
        try? FileManager.default.removeItem(at: url)
    }

    private func persistSources() {
        do { try store.write("sources.json", userSources) }
        catch { NSLog("[Store] failed to persist sources: %@", String(describing: error)) }
    }

    private func persistPassages(sourceId: String, _ passages: [Passage]) {
        do { try store.write("passages/\(sourceId).json", passages) }
        catch { NSLog("[Store] failed to persist passages for %@: %@", sourceId, String(describing: error)) }
    }

    // MARK: - data/sources.json (a dict keyed by id)

    private struct RegistryDTO: Decodable {
        var title: String
        var short: String
        var type: String
        var jurisdiction: String?
        var asAt: Date
        var licence: String?
        var currencyWarning: String?
    }

    private static func decodeRegistry(_ url: URL) -> [Source] {
        do {
            let dict = try JSONCoding.decoder.decode([String: RegistryDTO].self, from: Data(contentsOf: url))
            return dict.keys.sorted().compactMap { id in
                guard let d = dict[id] else { return nil }
                return Source(id: id, title: d.title, shortName: d.short,
                              type: SourceType(rawValue: d.type) ?? .guidance,
                              jurisdiction: d.jurisdiction ?? "SG", asAt: d.asAt, domains: domains(forId: id),
                              licenceNote: d.licence ?? "", currencyWarning: d.currencyWarning,
                              addedAt: d.asAt, isSeed: true)
            }
        } catch {
            NSLog("[Store] seed registry decode failed: %@", String(describing: error))
            return []
        }
    }

    private static func domains(forId id: String) -> [String] {
        if id.hasPrefix("pdpa") || id.hasPrefix("pdpc") { return ["Data protection"] }
        return []
    }
}
