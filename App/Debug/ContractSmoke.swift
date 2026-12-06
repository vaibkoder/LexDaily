#if DEBUG
import Foundation
import LexCore

/// Constructs one instance of every public LexCore struct and enum through the public inits, so
/// `make build` proves the App can. Never called; it only has to compile.
func contractSmoke() async {
    let now = Date()
    let url = URL(filePath: "/dev/null")

    // Model: concepts and scheduling state
    _ = ConceptStatus.active
    _ = FSRSPhase.new
    let concept = Concept(id: "c", statement: "s", domain: "d", topic: "t", status: .active)
    _ = ConceptState(conceptId: "c", stability: 1, difficulty: 5, due: now, reps: 0, lapses: 0, phase: .new)

    // Model: knowhow, matters, debriefs
    let redacted = Redactor.redact("x", aliases: [], extraTerms: [], keepOriginal: []).redacted
    let options = AnonymisationOptions()
    _ = Nugget(id: "n", whatHappened: "a", whatWorked: "b", tags: NuggetTags(), anonymisation: options, createdAt: now)
    let cadence = DebriefCadence(weekday: 6, hour: 17, minute: 30)
    _ = Matter(id: "m", codename: "Project Kestrel", cadence: cadence)
    let alias = AliasEntry(realName: "r", placeholder: "[CLIENT]")
    _ = DebriefRole.lex
    let turn = DebriefTurn(role: .user, text: redacted, at: now)
    _ = Debrief(id: "d", matterId: "m", turns: [turn], createdAt: now, keepTranscript: false)
    _ = ToCheckItem(id: "t", claim: "c", quote: "q", createdAt: now)

    // Model: progress outputs
    _ = PathNode(domain: "d", topic: "t", state: NodeState.fresh, conceptIds: ["c"], isCurrent: true)
    _ = StreakSummary(weeks: 1, target: 5, daysThisWeek: 2, freezesBanked: 0,
                      recentWeeks: [WeekState.hit, .missed, .frozen, .paused, .inProgress(days: 2)])
    _ = MapTile(law: "l", practice: "p", conceptIds: [])
    _ = CoverageRow(domain: "d", reviewed90d: 0.5, neverTested: 1)

    // Model: questions
    let question = Question(id: "q", domain: "d", topic: "t", category: QuestionCategory.hypothetical,
                            format: QuestionFormat.issueSpot, practiceContext: "p", prompt: "p", modelAnswer: "a",
                            rubric: [RubricPoint(point: "p", cites: ["c1"])],
                            citations: [Citation(id: "c1", source: "s", locator: "l", anchor: "a")],
                            timeSec: 60, difficulty: 2, currency: Currency(status: CurrencyStatus.current, note: ""),
                            whyItMatters: "w", origin: QuestionOrigin.generated(model: "m", promptVersion: "v"))
    _ = [QuestionOrigin.seed, .nugget(nuggetId: "n")]

    // Model: reviews and sessions
    _ = ReviewEvent(id: UUID(), questionId: "q", sessionId: UUID(), shownAt: now, answeredAt: now, activeSeconds: 1,
                    confidence: Confidence.sure, grader: GraderKind.auto, rubricHits: [0],
                    conceptRatings: ["c": ReviewRating.good], overridden: false, disputed: false,
                    flag: FlagReason.other)
    _ = SessionRecord(id: UUID(), mode: SessionMode.daily, startedAt: now, activeMinutes: 1, questionIds: ["q"], completed: false)
    let item = SessionItem(id: "q", question: question, block: SessionBlock.scenario, probe: ProbeKind.rust)
    let outcome = ItemOutcome(grader: .selfGraded, rubricHits: [], activeSeconds: 0)

    // Model: settings and quests
    let ack = Acknowledgement(acknowledgedAt: now, version: 1)
    let settings = AppSettings(sprint: Sprint(domain: "pdpa", until: now, label: "l"))
    _ = QuestState(weekStart: now, quests: [Quest(id: "q", kind: QuestKind.sessions, target: 3, progress: 0)])

    // Model: sources
    let source = Source(id: "s", title: "t", shortName: "s", type: SourceType.guidance, asAt: now, addedAt: now)
    let passage = Passage(id: "s#1", sourceId: "s", locator: "1", text: "x")

    // Contracts
    let keys: KeyStore = InMemoryKeyStore(nil)
    let request = LLMRequest(system: "s", user: redacted,
                             output: OutputSchema(name: "o", schema: JSONValue.object(["a": .array([.null, .bool(true)])])),
                             maxTokens: 1, promptVersion: "v")
    _ = [ModelTier.main]
    _ = [AIError.noKey, .acknowledgementLapsed, .offline, .rateLimited, .server("s"), .badOutput("b")]
    let clock: LexClock = FixedClock(now)
    _ = SystemClock().now
    _ = try? await OfflineLLM().run(request)

    // Store
    let store = FileStore(root: url)
    let repos = Repositories.make(store: store, seedQuestionURLs: [], seedRegistryURL: nil)
    _ = Repositories(questions: QuestionRepository(store: store, seeds: []),
                     concepts: ConceptRepository(store: store, seeds: []),
                     events: EventLog(store: store), sessions: SessionLog(store: store),
                     sources: SourceRepository(store: store, seedRegistryURL: nil),
                     nuggets: NuggetRepository(store: store), matters: MatterRepository(store: store),
                     settings: SettingsRepository(store: store), vetting: VetRepository(store: store))
    _ = try? await BackupBundle.export(repos)

    // Scheduling
    let scheduler = FSRSScheduler()
    _ = scheduler.retrievability(scheduler.newState(conceptId: "c", now: now), at: now)
    _ = RatingMapper.conceptRatings(question: question, outcome: outcome)
    _ = SessionPlanner.plan(now: now, mode: .daily, settings: settings, concepts: [concept], states: [:],
                            questions: [question], history: [], calendar: clock.calendar)

    // Grounding and privacy
    _ = GroundingWall.check(question, sources: ["s": source], passages: [passage])
    _ = RedactionResult(redacted: redacted,
                        replacements: [Replacement(original: "o", placeholder: "p", kind: RedactionKind.nric)])
    _ = Anonymiser.apply("x", options: options, aliases: [alias])

    // AI
    let gate = AIGate(inner: FakeLLM(), keys: keys, currentAck: { ack }, clock: clock)
    _ = AnthropicClient(keys: keys)
    _ = GradeResult(hits: [0], evidence: [0: "e"], corrections: [1: "c"], feedback: "f")
    _ = ConceptProposal(concept: concept, anchor: "a", anchorPassageId: "s#1")
    _ = try? await AnswerGrader.grade(question: question, answer: redacted, llm: gate)

    // Ingest, pipeline, progress, util, demo
    _ = [LocatorStyle.pages]
    _ = [IngestError.scannedPDF, .unsupportedType, .unreadable]
    _ = Ingest.chunk("x", sourceId: "s", style: nil)
    _ = Staleness.apply(sources: [source], concepts: [concept], now: now)
    _ = ProgressMath.pathNodes(domain: "d", concepts: [concept], states: [:], now: now)
    _ = Area(key: "k", name: "n", core: true, icon: "i", color: "c")
    _ = Taxonomy.areaKey(forDomain: "d")
    _ = try? JSONCoding.encoder.encode(item)
    await DemoData.seedAll(into: repos, now: now)
}
#endif
