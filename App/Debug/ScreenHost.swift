import SwiftUI
import LexCore

/// DEBUG host for screens no tab root reaches (architecture §14), shown full-screen by RootView:
/// B4–B7 → the S3 format view with the first seed of that format (B5 = IssueSpotView's graded state);
/// E4 → TriageView with the first non-seed source. The hosted view reads the `:<state>` part itself.
struct ScreenHost: View {
    let screen: LaunchScreen
    @Environment(AppServices.self) private var services
    @State private var loaded = false
    @State private var item: SessionItem?
    @State private var sourceId: String?

    var body: some View {
        NavigationStack {
            Group {
                if !loaded {
                    ProgressView()
                } else {
                    hosted
                }
            }
        }
        .task { await load() }
    }

    @ViewBuilder private var hosted: some View {
        switch screen.id {
        case "B4", "B5", "B6", "B7":
            if let item {
                formatView(item)
            } else {
                missing("No seed question for \(screen.id)")
            }
        case "E4":
            if let sourceId {
                TriageView(sourceId: sourceId)
            } else {
                missing("No demo source (L1)")
            }
        default:
            missing("ScreenHost doesn't host \(screen.id)")
        }
    }

    @ViewBuilder private func formatView(_ item: SessionItem) -> some View {
        switch item.question.format {
        case .issueSpot: IssueSpotView(item: item, onDone: done)
        case .clauseClinic: ClauseClinicView(item: item, onDone: done)
        default: ExplainItView(item: item, onDone: done)
        }
    }

    private func missing(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary).padding()
    }

    private func done(_ outcome: ItemOutcome) {
        NSLog("[Screen] %@ done grader=%@ hits=%d", screen.tag, outcome.grader.rawValue, outcome.rubricHits.count)
    }

    private func load() async {
        switch screen.id {
        case "B4", "B5":
            item = screen.tag == "B5:currency" ? await firstSeedNeedingCheck() : await firstSeed(.issueSpot, block: .scenario)
        case "B6": item = await firstSeed(.clauseClinic, block: .clinic)
        case "B7": item = await firstSeed(.explainIt, block: .explain)
        case "E4": sourceId = await services.repos.sources.sources().first { !$0.isSeed }?.id
        default: break
        }
        loaded = true
    }

    /// `B5:currency` (RD3): the first issue-spot seed flagged "check" that cites a source with a currency warning.
    private func firstSeedNeedingCheck() async -> SessionItem? {
        let warned = Set(await services.repos.sources.sources()
            .filter { $0.currencyWarning != nil || $0.supersededBy != nil }.map(\.id))
        let q = await services.repos.questions.all().first { q in
            q.format == .issueSpot && q.currency.status != .current && q.citations.contains { warned.contains($0.source) }
        }
        return q.map { SessionItem(id: $0.id, question: $0, block: .scenario) }
    }

    private func firstSeed(_ format: QuestionFormat, block: SessionBlock) async -> SessionItem? {
        let questions = await services.repos.questions.all()
        guard let q = questions.first(where: { $0.format == format && ($0.origin ?? .seed) == .seed }) else { return nil }
        return SessionItem(id: q.id, question: q, block: block)
    }
}
