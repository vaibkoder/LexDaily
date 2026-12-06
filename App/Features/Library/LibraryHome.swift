import SwiftUI
import UniformTypeIdentifiers
import LexCore

// E1 Library — pushed from Me (route .library). Pushed roots never create a NavigationStack: the three
// steps below push onto Me's ambient one, each via its own `.navigationDestination(item:)` slot, so each
// is independently poppable (E2 → back → E3 → back → E1).
struct LibraryHome: View {
    @Environment(AppServices.self) private var services

    @State private var sources: [Source] = []
    @State private var questionCounts: [String: Int] = [:]
    @State private var loaded = false

    @State private var redactionModel: LibraryImportModel?
    @State private var tagModel: LibraryImportModel?
    @State private var triageSourceId: String?

    @State private var showAddSourceOptions = false
    @State private var showFileImporter = false
    @State private var showPasteSheet = false
    @State private var showAckSheet = false
    @State private var importError: String?
    @State private var supersedeTarget: Source?
    @State private var deleteTarget: Source?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                if loaded, !sources.contains(where: { !$0.isSeed }) {
                    // Empty state: only the built-in seed bank so far.
                    LexTalkRow(text: "Only the starter bank so far. Add your own precedent, chapter or notes and I'll quiz you on it.",
                               pose: .think, mascotSize: 72)
                }

                Button("Add a source") { tapAddSource() }
                    .buttonStyle(.chunky(.blue))

                if loaded, !sources.isEmpty {
                    ForEach(sources) { source in
                        SourceRow(typeTag: source.type.libraryTag, title: source.title,
                                 jurisdiction: source.jurisdiction, asAt: Self.asAtLabel(source.asAt),
                                 questionCount: questionCounts[source.id] ?? 0,
                                 currency: currency(of: source),
                                 heldBackNote: heldBackNote(for: source))
                            .contextMenu { contextMenu(for: source) }
                    }
                }
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .navigationTitle("Library")
        .task { await load() }
        .task { await handleScreenJump() }
        .confirmationDialog("Add a source", isPresented: $showAddSourceOptions, titleVisibility: .visible) {
            Button("Import a file") { showFileImporter = true }
            Button("Paste text") { showPasteSheet = true }
            Button("Cancel", role: .cancel) {}
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item]) { result in
            Task { await handleFileImportResult(result) }
        }
        .sheet(isPresented: $showPasteSheet) {
            PasteTextSheet { text in Task { await startImport(rawText: text, fileName: nil) } }
        }
        .sheet(isPresented: $showAckSheet) {
            AcknowledgementSheet(onDone: {
                showAckSheet = false
                showAddSourceOptions = true
            })
        }
        .sheet(item: $supersedeTarget) { target in
            MarkSupersededSheet(source: target, candidates: sources.filter { $0.id != target.id }) { newerId in
                Task { await markSuperseded(target, by: newerId) }
            }
        }
        .confirmationDialog("Delete source?", isPresented: Binding(get: { deleteTarget != nil },
                                                                   set: { if !$0 { deleteTarget = nil } }),
                            titleVisibility: .visible, presenting: deleteTarget) { target in
            Button("Delete", role: .destructive) { Task { await delete(target) } }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: { _ in
            Text("Questions and concepts built from it will be retired.")
        }
        .alert("Couldn't add that source", isPresented: Binding(get: { importError != nil },
                                                                 set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
        .navigationDestination(item: $redactionModel) { model in
            RedactionCheckView(model: model, onContinue: { tagModel = model })
        }
        .navigationDestination(item: $tagModel) { model in
            TagSourceView(model: model, onSaved: { sourceId in
                Task {
                    await LibraryMaintenance.applyStaleness(services.repos, now: services.clock.now)
                    await load()
                }
                triageSourceId = sourceId
            })
        }
        .navigationDestination(item: $triageSourceId) { sourceId in
            TriageView(sourceId: sourceId)
        }
        .screenReady("E1")
    }

    @ViewBuilder
    private func contextMenu(for source: Source) -> some View {
        if !source.isSeed {
            Button("Mark superseded…") { supersedeTarget = source }
            Button("Delete", role: .destructive) { deleteTarget = source }
        }
    }

    // MARK: - Load

    private func load() async {
        let all = await services.repos.sources.sources()
        let questions = await services.repos.questions.all()
        var counts: [String: Int] = [:]
        for q in questions {
            for c in q.citations { counts[c.source, default: 0] += 1 }
        }
        // `-screen E1:empty` shows the only-seed-sources empty state (display-only).
        let shown = LaunchArgs.screen?.tag == "E1:empty" ? all.filter { $0.isSeed } : all
        sources = shown.sorted { $0.addedAt > $1.addedAt }
        questionCounts = counts
        loaded = true
    }

    /// Seed sources never reach here: the context menu hides Delete for `isSeed`.
    private func delete(_ source: Source) async {
        guard !source.isSeed else { return }
        deleteTarget = nil
        await LibraryMaintenance.retireDependents(ofSource: source.id, services.repos)
        await services.repos.sources.remove(source.id)
        await load()
    }

    private func markSuperseded(_ source: Source, by newerId: String) async {
        var updated = source
        updated.supersededBy = newerId
        await services.repos.sources.update(updated)
        await LibraryMaintenance.applyStaleness(services.repos, now: services.clock.now)   // invariant 2: pause now
        await load()
    }

    // MARK: - Add a source

    private func tapAddSource() {
        Task {
            if await acknowledgementLapsed() {
                showAckSheet = true
            } else {
                showAddSourceOptions = true
            }
        }
    }

    private func acknowledgementLapsed() async -> Bool {
        let ack = await services.repos.settings.currentAck()
        switch AcknowledgementStatus.compute(ack: ack, now: services.clock.now) {
        case .missing, .lapsed: return true
        case .valid, .expiringSoon: return false
        }
    }

    private func handleFileImportResult(_ result: Result<URL, Error>) async {
        switch result {
        case .failure:
            importError = "Couldn't read that file."
        case .success(let url):
            await importFile(url)
        }
    }

    private func importFile(_ url: URL) async {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let ext = url.pathExtension.lowercased()
        let aliases = await services.repos.matters.aliases()
        do {
            if ext == "jsonl" {
                let sourceId = UUID().uuidString   // one id end to end: ingest, passages and the saved source
                let passages = try Ingest.pagedPack(from: url, sourceId: sourceId)
                redactionModel = LibraryImportModel(sourceId: sourceId, pagedPassages: passages,
                                                    fileName: url.lastPathComponent, aliases: aliases)
            } else if ["pdf", "docx", "txt", "md"].contains(ext) {
                let text = try Ingest.text(from: url)
                redactionModel = LibraryImportModel(rawText: text, fileName: url.lastPathComponent,
                                                    aliases: aliases)
            } else {
                importError = "LexDaily can't read .\(ext) files yet. Try PDF, Word, text, markdown or a paged pack."
            }
        } catch IngestError.scannedPDF {
            importError = "Scanned PDFs aren't supported yet — they need a text layer."
        } catch {
            importError = "Couldn't read that file."
        }
    }

    private func startImport(rawText: String, fileName: String?) async {
        let aliases = await services.repos.matters.aliases()
        redactionModel = LibraryImportModel(rawText: rawText, fileName: fileName, aliases: aliases)
    }

    // MARK: - `-screen E2`/`E3` jumps (architecture §14)

    private func handleScreenJump() async {
        if LaunchArgs.screen?.tag == "E1:delete" {   // E1 with the delete confirmation up
            try? await Task.sleep(for: .milliseconds(700))   // let the push settle, or the dialog is dropped
            deleteTarget = await services.repos.sources.sources().first { !$0.isSeed }
            return
        }
        guard LaunchArgs.isScreen("E2", "E3") else { return }
        let aliases = await services.repos.matters.aliases()
        let model = LibraryImportModel.demo(aliases: aliases, now: services.clock.now)
        switch LaunchArgs.screen?.state {
        case "toggled": model.keepOriginal.insert("Acme Holdings")
        case "highrisk": model.pendingHighRisk = model.replacements.first { $0.kind.isHighRisk }
        case "blocked": model.clientDerived = true
        case "unset": model.asAt = nil   // E2 with as-at not yet chosen: Save disabled
        default: break
        }
        if LaunchArgs.isScreen("E3") {
            redactionModel = model
        } else {
            tagModel = model
        }
    }

    /// Invariant 2: superseded / past its horizon → stale (its concepts are paused); a currency warning → check.
    private func currency(of source: Source) -> Badge.Status {
        if Staleness.isStale(source, now: services.clock.now) { return .stale }
        return source.currencyWarning == nil ? .current : .check
    }

    private func heldBackNote(for source: Source) -> String? {
        if source.supersededBy != nil { return "Superseded. Questions from it are held back." }
        if Staleness.isStale(source, now: services.clock.now) { return "Past its review date. Questions from it are held back until refreshed." }
        return source.currencyWarning
    }

    private static func asAtLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return f.string(from: date)
    }
}
