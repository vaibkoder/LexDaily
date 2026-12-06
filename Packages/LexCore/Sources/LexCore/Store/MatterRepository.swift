import Foundation

/// Persists `matters.json`, `aliases.json` (device-only), `debriefs/<id>.json` and `to_check.json`.
public actor MatterRepository {
    private let store: FileStore
    private var matterList: [Matter]
    private var aliasList: [AliasEntry]
    private var debriefList: [Debrief]
    private var toCheckList: [ToCheckItem]

    public init(store: FileStore) {
        self.store = store
        matterList = (try? store.read("matters.json", as: [Matter].self)) ?? []
        aliasList = (try? store.read("aliases.json", as: [AliasEntry].self)) ?? []
        toCheckList = (try? store.read("to_check.json", as: [ToCheckItem].self)) ?? []
        debriefList = Self.loadDebriefs(store)
    }

    public func matters() -> [Matter] { matterList }

    public func upsert(_ m: Matter) {
        if let i = matterList.firstIndex(where: { $0.id == m.id }) { matterList[i] = m } else { matterList.append(m) }
        persistMatters()
    }

    public func aliases() -> [AliasEntry] { aliasList }

    public func setAliases(_ a: [AliasEntry]) {
        aliasList = a
        persistAliases()
    }

    public func debriefs() -> [Debrief] { debriefList }

    public func saveDebrief(_ d: Debrief) {
        if let i = debriefList.firstIndex(where: { $0.id == d.id }) { debriefList[i] = d } else { debriefList.append(d) }
        do { try store.write("debriefs/\(d.id).json", d) }
        catch { NSLog("[Store] failed to persist debrief %@: %@", d.id, String(describing: error)) }
    }

    public func deleteDebrief(_ id: String) {
        debriefList.removeAll { $0.id == id }
        let url = store.root.appendingPathComponent("debriefs/\(id).json")
        try? FileManager.default.removeItem(at: url)
    }

    public func toCheck() -> [ToCheckItem] { toCheckList }

    public func upsertToCheck(_ t: ToCheckItem) {
        if let i = toCheckList.firstIndex(where: { $0.id == t.id }) { toCheckList[i] = t } else { toCheckList.append(t) }
        persistToCheck()
    }

    private func persistMatters() {
        do { try store.write("matters.json", matterList) }
        catch { NSLog("[Store] failed to persist matters: %@", String(describing: error)) }
    }

    private func persistAliases() {
        do { try store.write("aliases.json", aliasList) }
        catch { NSLog("[Store] failed to persist aliases: %@", String(describing: error)) }
    }

    private func persistToCheck() {
        do { try store.write("to_check.json", toCheckList) }
        catch { NSLog("[Store] failed to persist to-check items: %@", String(describing: error)) }
    }

    private static func loadDebriefs(_ store: FileStore) -> [Debrief] {
        let dir = store.root.appendingPathComponent("debriefs")
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return [] }
        return files.filter { $0.pathExtension == "json" }.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONCoding.decoder.decode(Debrief.self, from: data)
        }
    }
}
