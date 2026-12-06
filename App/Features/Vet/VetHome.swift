import SwiftUI
import LexCore

/// Vet questions — pushed from Me. The user's quality pass over the bank: a verdict and an optional note
/// per question, then export everything as Markdown. Verdicts are record-only: nothing
/// here retires a question or changes what's scheduled. Pushed roots never create a `NavigationStack`.
struct VetHome: View {
    @Environment(AppServices.self) private var services
    @State private var model = VetHomeModel()
    @State private var selected: Question?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: LexSpacing.lg) {
                header
                filters
                if model.loaded, model.visible.isEmpty {
                    Text("No questions match these filters.")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                }
                ForEach(model.visible) { q in row(q) }
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .navigationTitle("Vet questions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { exportButton } }
        .navigationDestination(item: $selected) { q in
            VetQuestionView(question: q,
                            nextNotVetted: { model.nextNotVetted(after: $0) },
                            onNext: { selected = $0 },
                            onSaved: { model.apply($0, now: services.clock.now) },
                            onCleared: { model.remove($0, now: services.clock.now) })
                .id(q.id)
        }
        .task { await load() }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(model.vettedCount) vetted of \(model.questions.count)")
                .font(LexFont.heading).foregroundStyle(Color.lexText)
            Text("Verdicts are only recorded. Nothing changes in your practice until the bank is updated from the export.")
                .font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
            if model.vettedCount == 0 {
                Text("Vet at least one question to enable Export.")
                    .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
            }
            if let error = model.exportError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(LexFont.meta).foregroundStyle(Color.lexRedText)
            }
        }
    }

    @ViewBuilder private var exportButton: some View {
        if let url = model.exportURL {
            ShareLink(item: url) { Label("Export", systemImage: "square.and.arrow.up") }
        } else {
            Button {} label: { Label("Export", systemImage: "square.and.arrow.up") }
                .disabled(true)
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            chipRow(VetFilter.allCases, selection: $model.filter) { f in
                (f.rawValue + (f == .all ? "" : " \(model.count(for: f))"), f.icon)
            }
            chipRow(VetOriginFilter.allCases, selection: $model.originFilter) { ($0.rawValue, nil) }
        }
    }

    private func chipRow<T: Identifiable & Equatable>(_ items: [T], selection: Binding<T>,
                                                      label: @escaping (T) -> (String, String?)) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items) { item in
                    let (text, icon) = label(item)
                    Button { selection.wrappedValue = item } label: {
                        Pill(text, isOn: selection.wrappedValue == item, icon: icon)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection.wrappedValue == item ? .isSelected : [])
                }
            }
        }
    }

    private func row(_ q: Question) -> some View {
        Button { selected = q } label: {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(q.topic)
                            .font(LexFont.eyebrow).lexEyebrowStyle()
                            .foregroundStyle(Color.lexTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold)).foregroundStyle(Color.lexTextTertiary)
                    }
                    Text(q.prompt)
                        .font(LexFont.body).foregroundStyle(Color.lexText)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        VetVerdictBadge(verdict: model.records[q.id]?.verdict)
                        if q.retiredReason != nil {
                            Badge("Retired", tint: .lexTextSecondary, tintLight: .lexSurface2, icon: "archivebox.fill")
                        }
                        Text(q.id).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Load (+ DEBUG `-screen VET:…`)

    private func load() async {
        #if DEBUG
        if LaunchArgs.screen?.id == "VET", services.isDemo { await seedDemoRecords() }
        #endif
        await model.load(repos: services.repos, now: services.clock.now)
        #if DEBUG
        if LaunchArgs.screen?.id == "VET", selected == nil {
            let state = LaunchArgs.screen?.state ?? "list"
            if state != "list" { selected = model.questions.first }
            if state == "list" { ScreenReady.log(["VET"]) }
        }
        #endif
    }

    #if DEBUG
    /// Real records through the repository (demo data only), so the list and detail screens have something to show.
    private func seedDemoRecords() async {
        guard await services.repos.vetting.all().isEmpty else { return }
        let ids = await services.repos.questions.all().sorted { $0.id < $1.id }.prefix(4).map(\.id)
        let verdicts: [(VetVerdict, String)] = [
            (.tweak, "Option C is arguably also right. Reword the stem."), (.approve, ""),
            (.reject, "Duplicates an earlier question."), (.approve, "Good one."),
        ]
        for (id, (verdict, note)) in zip(ids, verdicts) {
            try? await services.repos.vetting.save(
                VetRecord(questionId: id, verdict: verdict, note: note, updatedAt: services.clock.now))
        }
    }
    #endif
}
