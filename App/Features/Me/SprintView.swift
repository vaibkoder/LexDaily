import SwiftUI
import LexCore

/// F3 Sprint — a time-boxed, single-area focus mode ahead of a known deadline (architecture §5.1
/// `Sprint`, §5.6, §10: `SessionPlanner` reweights `.sprint` sessions toward `settings.sprint`'s
/// domain/topics). Pushed from Me; pushed roots never create a `NavigationStack`.
struct SprintView: View {
    var prefill: SprintPrefill?

    @Environment(AppServices.self) private var services

    @State private var settings = AppSettings()
    @State private var concepts: [Concept] = []
    @State private var states: [String: ConceptState] = [:]

    @State private var description = ""
    @State private var areaKey: String?
    @State private var topics: Set<String> = []
    @State private var until = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                if let active = settings.sprint {
                    activeBanner(active)
                }
                LexTalkRow(text: "What's coming up?")
                // A short label, not client details (§8 point 7: it's alias-redacted before storage anyway).
                TextAreaAnswer(text: $description,
                              placeholder: "A short label, e.g. Vendor DD call · no client names")
                areaPicker
                if areaKey != nil, !availableTopics.isEmpty {
                    topicPicker
                }
                summaryCard
                if areaKey != nil, inScopeConcepts.isEmpty {
                    Text("Nothing from your library in this area yet. Add a source first.")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                }
                Button(settings.sprint == nil ? "Start sprint" : "Update sprint", action: start)
                    .buttonStyle(.chunky(canStart ? .orange : .disabled))
                    .disabled(!canStart)
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .navigationTitle("Sprint")
        .task { await load() }
        .screenReady("F3")
    }

    // MARK: - Sections

    private var areaPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Area").font(LexFont.button).foregroundStyle(Color.lexTextSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(availableAreas, id: \.key) { area in
                        Button { selectArea(area.key) } label: {
                            Pill(area.name, isOn: areaKey == area.key)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var topicPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Topics (optional)").font(LexFont.button).foregroundStyle(Color.lexTextSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(availableTopics, id: \.self) { topic in
                        Button { toggleTopic(topic) } label: {
                            Pill(topic, isOn: topics.contains(topic))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var summaryCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Until").font(LexFont.body).foregroundStyle(Color.lexText)
                    Spacer()
                    DatePicker("Until", selection: $until, in: services.clock.now..., displayedComponents: .date)
                        .labelsHidden()
                }
                Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                HStack {
                    Text("Daily load").font(LexFont.body).foregroundStyle(Color.lexText)
                    Spacer()
                    Text("20 min").font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
                }
                Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                HStack {
                    Text("In scope").font(LexFont.body).foregroundStyle(Color.lexText)
                    Spacer()
                    Text("\(inScopeConcepts.count) concepts · \(rustyCount) rusty")
                        .font(LexFont.body)
                        .foregroundStyle(Color.lexTextSecondary)
                }
            }
        }
    }

    private func activeBanner(_ sprint: Sprint) -> some View {
        Card(chunky: true) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Sprint active").font(LexFont.heading).foregroundStyle(Color.lexText)
                Text("\(sprint.label) · until \(Self.dateLabel(sprint.until))")
                    .font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
                Button("End sprint", action: endSprint)
                    .buttonStyle(.chunky(.red, size: .small))
            }
        }
    }

    // MARK: - Derived data

    private var availableAreas: [Area] {
        // Areas with something in the library first, so the useful chips aren't scrolled off-screen.
        let stocked = Set(concepts.map(\.domain))
        let chosen = Taxonomy.areas.filter { settings.areas.contains($0.key) }
        return chosen.filter { stocked.contains($0.name) } + chosen.filter { !stocked.contains($0.name) }
    }

    private var selectedAreaName: String? {
        areaKey.flatMap { key in Taxonomy.areas.first { $0.key == key }?.name }
    }

    private var availableTopics: [String] {
        guard let name = selectedAreaName else { return [] }
        return Array(Set(concepts.filter { $0.domain == name }.map(\.topic))).sorted()
    }

    private var inScopeConcepts: [Concept] {
        guard let name = selectedAreaName else { return [] }
        return concepts.filter { $0.domain == name && (topics.isEmpty || topics.contains($0.topic)) }
    }

    private var rustyCount: Int {
        let scheduler = FSRSScheduler()
        return inScopeConcepts.filter { c in
            guard let s = states[c.id], let r = scheduler.retrievability(s, at: services.clock.now) else { return false }
            return r < 0.7
        }.count
    }

    private var canStart: Bool {
        areaKey != nil && !inScopeConcepts.isEmpty
            && !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Actions

    private func selectArea(_ key: String) {
        areaKey = key
        topics = []
    }

    private func toggleTopic(_ topic: String) {
        if topics.contains(topic) { topics.remove(topic) } else { topics.insert(topic) }
    }

    private func start() {
        guard let areaKey else { return }
        let rawLabel = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let endDate = until
        let chosenTopics = Array(topics)
        Task {
            // Invariant 3, §8 point 7: the free-text sprint label passes the alias pass before storage.
            let aliases = await services.repos.matters.aliases()
            let label = Redactor.redact(rawLabel, aliases: aliases, extraTerms: [], keepOriginal: []).redacted.value
            let sprint = Sprint(domain: areaKey, topics: chosenTopics, until: endDate, label: label)
            await services.repos.settings.update { $0.sprint = sprint }
            settings.sprint = sprint
        }
    }

    private func endSprint() {
        Task {
            await services.repos.settings.update { $0.sprint = nil }
            settings.sprint = nil
        }
    }

    // MARK: - Load

    private func load() async {
        settings = await services.repos.settings.settings()
        concepts = await services.repos.concepts.all()
        states = await services.repos.concepts.states()
        if let prefill {
            areaKey = prefill.domain
            topics = Set(prefill.topics)
        }
        until = services.clock.calendar.date(byAdding: .day, value: 14, to: services.clock.now) ?? services.clock.now
    }

    private static func dateLabel(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }
}
