import Foundation
import LexCore

/// Loaded snapshot for D2: active matters and open to-check items.
struct DebriefHomeModel {
    var matters: [Matter] = []
    var toCheck: [ToCheckItem] = []

    static func load(services: AppServices) async -> DebriefHomeModel {
        let matters = await services.repos.matters.matters().filter(\.active)
        let toCheck = await services.repos.matters.toCheck().filter { !$0.resolved }
        return DebriefHomeModel(matters: matters, toCheck: toCheck)
    }
}

/// The alias list's auto-suggest (00-master.md "Prototype gaps: decisions"): the next unused
/// "[CLIENT A]", "[CLIENT B]", … placeholder. Shared by `AliasListView`.
enum AliasSuggestion {
    static func next(existing: [AliasEntry]) -> String {
        let used = Set(existing.map(\.placeholder))
        var index = 0
        while true {
            let candidate = "[CLIENT \(label(for: index))]"
            if !used.contains(candidate) { return candidate }
            index += 1
        }
    }

    private static func label(for index: Int) -> String {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        if index < letters.count { return String(letters[index]) }
        let first = letters[(index / letters.count) - 1]
        let second = letters[index % letters.count]
        return "\(first)\(second)"
    }
}
