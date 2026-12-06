import SwiftUI
import LexCore

// D2 Active matters — tab root (architecture §5.6). Consumes route `.debrief(matterId:)`: nil stays on
// D2; a matter id pushes straight to D3 for that matter, then clears the route (architecture §14).
struct DebriefHome: View {
    @Environment(AppServices.self) private var services

    @State private var matters: [Matter] = []
    @State private var toCheck: [ToCheckItem] = []
    @State private var loaded = false

    @State private var showAddMatter = false
    @State private var showAliasList = false
    @State private var talkMatter: Matter?
    @State private var nuggetsModel: DebriefNuggetsModel?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    if loaded, matters.isEmpty {
                        // Empty state: Lex plus one line (codenames only, so no names are invited here).
                        LexTalkRow(text: "No matters yet. Add one by codename and I'll nudge you to debrief it.",
                                   pose: .think, mascotSize: 72)
                    } else {
                        LexTalkRow(text: greeting, pose: .wow)
                        ForEach(matters) { matter in
                            MatterCard(codename: matter.codename, tags: tags(for: matter),
                                      lastDebriefMeta: lastDebriefMeta(matter),
                                      onMic: { talkMatter = matter })
                                // The card's mic is icon-only: expose the row as one "debrief" button.
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(matter.codename), \(lastDebriefMeta(matter))")
                                .accessibilityHint("Starts a debrief")
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction { talkMatter = matter }
                                .contextMenu {
                                    Button("Archive matter") { Task { await archive(matter) } }
                                }
                        }
                    }

                    Button("+ Add a matter") { showAddMatter = true }
                        .buttonStyle(.chunky(.ghost))

                    if !toCheck.isEmpty {
                        VStack(alignment: .leading, spacing: LexSpacing.sm) {
                            Text("To check").font(LexFont.heading).foregroundStyle(Color.lexText)
                            ForEach(toCheck) { item in
                                DebriefToCheckRow(item: item, onResolve: { Task { await resolve(item) } })
                            }
                        }
                    }

                    aliasListRow
                }
                .padding(LexSpacing.gutter)
            }
            .background(Color.lexBoard)
            .navigationTitle("Debrief")
            .task { await load() }
            .task { await handleScreenJump() }
            .onAppear { consume(services.route) }
            .onChange(of: services.route) { _, route in consume(route) }
            .sheet(isPresented: $showAddMatter) {
                AddMatterView(onSaved: { matter in
                    Task {
                        await services.repos.matters.upsert(matter)
                        showAddMatter = false
                        await load()
                        await DebriefScheduling.matterListChanged(services)
                    }
                })
            }
            .navigationDestination(isPresented: $showAliasList) { AliasListView() }
            .navigationDestination(item: $talkMatter) { matter in
                DebriefTalkView(matter: matter, autoturn: LaunchArgs.screen?.tag == "D3:autoturn",
                                onDone: { nuggetsModel = $0 })
            }
            .navigationDestination(item: $nuggetsModel) { model in
                DebriefNuggetsView(model: model, onFinished: {
                    nuggetsModel = nil
                    talkMatter = nil
                    Task { await load() }
                })
            }
        }
    }

    private var greeting: String {
        "\(matters.count) active matter\(matters.count == 1 ? "" : "s")."
    }

    private var aliasListRow: some View {
        Button { showAliasList = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.lexTextTertiary)
                    .accessibilityHidden(true)
                Text("Alias list").font(LexFont.button.weight(.black)).textCase(nil)
                Spacer()
                Text("Stays on this device").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.lexTextTertiary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.lexText)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Archived matters leave D2 and stop nudging (their notifications are cancelled, the rest re-armed).
    private func archive(_ matter: Matter) async {
        var archived = matter
        archived.active = false
        await services.repos.matters.upsert(archived)
        await load()
        await DebriefScheduling.matterListChanged(services, archivedMatterId: matter.id)
    }

    private func tags(for matter: Matter) -> [String] { [matter.dealType, matter.side].compactMap { $0 } }

    private func lastDebriefMeta(_ matter: Matter) -> String {
        guard let last = matter.lastDebriefAt else { return "No debrief yet" }
        let days = services.clock.calendar.dateComponents([.day], from: last, to: services.clock.now).day ?? 0
        switch days {
        case ..<1: return "Last debrief today"
        case 1: return "Last debrief yesterday"
        default: return "Last debrief \(days) days ago"
        }
    }

    // MARK: - Load

    private func load() async {
        let model = await DebriefHomeModel.load(services: services)
        // `-screen D2:empty` shows the no-matters empty state (display-only).
        matters = LaunchArgs.screen?.tag == "D2:empty" ? [] : model.matters
        toCheck = model.toCheck
        loaded = true
        if LaunchArgs.isScreen("D2") { ScreenReady.log(["D2"]) }
    }

    private func resolve(_ item: ToCheckItem) async {
        var updated = item
        updated.resolved = true
        await services.repos.matters.upsertToCheck(updated)
        await load()
    }

    // MARK: - Route

    private func consume(_ route: AppRoute?) {
        guard case let .debrief(matterId) = route else { return }
        services.route = nil
        guard let matterId else { return }
        Task {
            let all = await services.repos.matters.matters()
            if let matter = all.first(where: { $0.id == matterId }) { talkMatter = matter }
        }
    }

    // MARK: - `-screen D2:add`/`D2:aliases`/`D3`/`D3:autoturn`/`D4` jumps (architecture §14)

    private func handleScreenJump() async {
        guard let screen = LaunchArgs.screen else { return }
        switch screen.id {
        case "D2":
            if screen.state == "add" { showAddMatter = true }
            if screen.state == "aliases" { showAliasList = true }
        case "D3":
            let all = await services.repos.matters.matters()
            talkMatter = all.first ?? Self.demoMatter
        case "D4":
            let all = await services.repos.matters.matters()
            let matter = all.first ?? Self.demoMatter
            let aliases = await services.repos.matters.aliases()
            nuggetsModel = DebriefNuggetsModel(matter: matter, debriefId: "demo-debrief",
                                               turns: Self.demoTranscript(aliases: aliases))
        default: break
        }
    }

    private static let demoMatter = Matter(id: "matter-heron", codename: "Heron", dealType: "HMA", side: "Owner side")

    /// A transcript exercising a real redaction (the alias "Acme Holdings" → its placeholder) and both
    /// extraction outcomes: 2 nugget-worthy sentences, then 1 question (→ a to-check item).
    private static func demoTranscript(aliases: [AliasEntry]) -> [DebriefTurn] {
        let now = Date()
        func turn(_ role: DebriefRole, _ text: String) -> DebriefTurn {
            let redacted = Redactor.redact(text, aliases: aliases, extraTerms: [], keepOriginal: []).redacted
            return DebriefTurn(role: role, text: redacted, at: now)
        }
        return [
            turn(.lex, "What was the hardest point this week?"),
            turn(.user, "We agreed to cap liability at 12 months' fees, not the contract value. "
                + "Acme Holdings pushed hard to carve data breaches out of the cap."),
            turn(.lex, "What was the fallback?"),
            turn(.user, "Is a two-year ramp-up normal for Asia new-builds?"),
        ]
    }
}

private struct DebriefToCheckRow: View {
    let item: ToCheckItem
    let onResolve: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WarnBox(text: item.claim)
            Button("Mark resolved", action: onResolve).buttonStyle(.chunky(.ghost, size: .small))
        }
    }
}
