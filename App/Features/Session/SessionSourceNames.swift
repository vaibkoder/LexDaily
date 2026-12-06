import Foundation
import LexCore

/// Source id → short name ("pdpa-act" → "PDPA"), so citation chips in B2/B3 read like the user's own
/// library rather than internal ids. Unknown ids fall back to the id itself.
enum SessionSourceNames {
    static func load(_ services: AppServices) async -> [String: String] {
        let sources = await services.repos.sources.sources()
        return Dictionary(sources.map { ($0.id, $0.shortName) }, uniquingKeysWith: { first, _ in first })
    }
}
