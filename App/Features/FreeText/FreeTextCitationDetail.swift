import SwiftUI
import LexCore

// RD3 — loads the stored passage behind a citation and shows `CitationDetailSheet`. Seed sources ship
// without text, so they say so; a user source shows the stored (already redacted) passage that holds
// the verified quote.

/// A citation opened from the review, `Identifiable` for `.sheet(item:)` (citation ids are per question).
struct FreeTextOpenCitation: Identifiable, Hashable {
    let citation: Citation
    var id: String { citation.id }
}

struct FreeTextCitationDetail: View {
    let citation: Citation
    let source: Source?
    let onDone: () -> Void

    @Environment(AppServices.self) private var services
    @State private var fullText: CitationFullText = .loading
    @State private var supersededByName: String?

    var body: some View {
        CitationDetailSheet(source: source, citation: citation, fullText: fullText,
                            supersededByName: supersededByName, onDone: onDone)
            .task {
                if let next = source?.supersededBy {
                    let all = await services.repos.sources.sources()
                    supersededByName = all.first { $0.id == next }.map { $0.shortName }
                }
                fullText = await load()
            }
    }

    private func load() async -> CitationFullText {
        guard let source else { return .unavailable }
        if source.isSeed { return .notStored }
        let passages = await services.repos.sources.passages(sourceId: source.id)
        // Only the passage that actually holds the verified quote — never a look-alike by locator.
        let match = passages.first { GroundingWall.contains(anchor: citation.anchor, in: $0.text) }
        return match.map { .text($0.text) } ?? .unavailable
    }
}
