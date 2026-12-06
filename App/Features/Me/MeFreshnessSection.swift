import SwiftUI
import LexCore

/// F2's freshness map: a law × practice grid (`MeFreshnessGrid`). One row per law, one column per
/// practice bucket; each cell is coloured by §11's thresholds. Tapping a cell opens `MeTileSheet`,
/// its stalest concepts with "Sprint this" (prefills F3).
struct MeFreshnessSection: View {
    var grid: MeFreshnessGrid
    var pausedCount: Int
    var onTapCell: (MeMapCell) -> Void
    /// Wide enough for the longest practice label ("Commercial") at any text size, so labels wrap the
    /// grid onto more rows instead of shrinking.
    @ScaledMetric(relativeTo: .subheadline) private var tileMin: CGFloat = 92

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text("Freshness map").font(LexFont.heading).foregroundStyle(Color.lexText)
            if grid.cells.isEmpty {
                Card { Text("Nothing tracked yet.").font(LexFont.body).foregroundStyle(Color.lexTextSecondary) }
            } else {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(grid.laws, id: \.self) { law in
                            lawRow(law)
                        }
                        legend
                    }
                }
            }
            if pausedCount > 0 {
                Text("\(pausedCount) concept\(pausedCount == 1 ? "" : "s") paused: a source needs checking.")
                    .font(LexFont.meta).foregroundStyle(Color.lexGoldText)
            }
        }
    }

    private func lawRow(_ law: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(law).font(LexFont.button).foregroundStyle(Color.lexTextSecondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: tileMin), spacing: 6)], spacing: 6) {
                ForEach(grid.buckets, id: \.self) { bucket in
                    if let cell = grid.cell(law: law, bucket: bucket) {
                        Button { onTapCell(cell) } label: { MeFreshnessCellView(cell: cell) }
                            .buttonStyle(.plain)
                    } else {
                        MeFreshnessCellView(cell: nil, bucket: bucket)
                    }
                }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 10) {
            legendItem(.lexGreen, "Fresh 90%+")
            legendItem(.lexGold, "Fading 70–89%")
            legendItem(.lexRed, "Rusty")
        }
        .font(LexFont.meta)
        .foregroundStyle(Color.lexTextTertiary)
        .accessibilityElement(children: .combine)
    }

    private func legendItem(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            Text(text)
        }
    }
}

/// One grid cell: the percentage over the short practice label, on the §11 level's colour.
/// Empty (no concepts in this law × practice pair) cells keep the column aligned.
private struct MeFreshnessCellView: View {
    var cell: MeMapCell?
    var bucket: MePracticeBucket?

    private var level: MeFreshnessLevel? { cell?.level }

    private var fill: Color {
        switch level {
        case .fresh: return .lexGreenLight
        case .fading: return .lexGoldLight
        case .rusty: return .lexRedLight
        case .new, .none: return .lexSurface2
        }
    }

    private var stroke: Color {
        switch level {
        case .fresh: return .lexGreen
        case .fading: return .lexGold
        case .rusty: return .lexRed
        case .new, .none: return .lexLine
        }
    }

    private var ink: Color {
        switch level {
        case .fresh: return .lexGreenText
        case .fading: return .lexGoldText
        case .rusty: return .lexRedText
        case .new, .none: return .lexTextTertiary
        }
    }

    private var valueText: String {
        guard let cell else { return "–" }
        return cell.percent.map { "\($0)%" } ?? "New"
    }

    private var label: String { (cell?.bucket ?? bucket)?.shortName ?? "" }

    var body: some View {
        VStack(spacing: 2) {
            Text(valueText)
                .font(LexFont.buttonSmall)
                .foregroundStyle(ink)
            Text(label)
                .font(LexFont.meta)
                .foregroundStyle(ink.opacity(0.9))
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(fill, in: RoundedRectangle(cornerRadius: LexRadius.xs + 2, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: LexRadius.xs + 2, style: .continuous)
            .strokeBorder(stroke, lineWidth: LexBorder.standard))
        .opacity(cell == nil ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        guard let cell else { return "\((bucket?.fullName) ?? ""): nothing tracked" }
        let value = cell.percent.map { "\($0)% fresh, \(cell.level.word)" } ?? cell.level.word
        return "\(cell.law), \(cell.bucket.fullName): \(value)"
    }
}

/// The stalest-first concept list for one freshness cell (F2's tile-tap sheet), with "Sprint this".
struct MeTileSheet: View {
    var cell: MeMapCell
    var concepts: [Concept]
    var onSprintThis: () -> Void

    private var canSprint: Bool { Taxonomy.areaKey(forDomain: cell.law) != nil }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(concepts) { concept in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(concept.statement).font(LexFont.body).foregroundStyle(Color.lexText)
                            // Seed concepts have no richer statement than their topic (`ConceptRepository`
                            // synthesises `statement = topic`); only show the topic line when it adds something.
                            if concept.topic != concept.statement {
                                Text(concept.topic).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                            }
                        }
                    }
                } header: {
                    Text("\(cell.law) · \(cell.bucket.fullName) — stalest first")
                }
                if canSprint {
                    Section {
                        Button("Sprint this", action: onSprintThis)
                            .buttonStyle(.chunky(.orange))
                            .listRowInsets(EdgeInsets())
                            .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle(cell.percent.map { "\($0)% fresh" } ?? "Not reviewed yet")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
