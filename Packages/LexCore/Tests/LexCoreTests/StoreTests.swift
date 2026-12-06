import Foundation
import Testing
@testable import LexCore

@Suite struct StoreTests {
    private func tempRoot() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("lexcore-store-tests-\(UUID().uuidString)")
    }

    private struct Widget: Codable, Equatable { var id: String; var n: Int }

    // MARK: - FileStore

    @Test func fileStoreWriteReadRoundTrips() throws {
        let store = FileStore(root: tempRoot())
        #expect(try store.read("missing.json", as: Widget.self) == nil)
        let w = Widget(id: "a", n: 1)
        try store.write("widget.json", w)
        #expect(try store.read("widget.json", as: Widget.self) == w)
        // Subdirectories are created on demand.
        try store.write("nested/dir/widget.json", w)
        #expect(try store.read("nested/dir/widget.json", as: Widget.self) == w)
    }

    @Test func fileStoreAppendLineAndReadLines() throws {
        let store = FileStore(root: tempRoot())
        #expect(try store.readLines("log.jsonl", as: Widget.self).isEmpty)
        try store.appendLine("log.jsonl", Widget(id: "a", n: 1))
        try store.appendLine("log.jsonl", Widget(id: "b", n: 2))
        let lines = try store.readLines("log.jsonl", as: Widget.self)
        #expect(lines == [Widget(id: "a", n: 1), Widget(id: "b", n: 2)])
    }

    @Test func fileStoreWipeRemovesEverything() throws {
        let store = FileStore(root: tempRoot())
        try store.write("widget.json", Widget(id: "a", n: 1))
        try store.wipe()
        #expect(try store.read("widget.json", as: Widget.self) == nil)
    }

    @Test func fileStoreSetExcludedFromBackupDoesNotThrow() throws {
        let store = FileStore(root: tempRoot())
        try store.setExcludedFromBackup(true)
        try store.setExcludedFromBackup(false)
    }

    // MARK: - Repository round trips

    @Test func questionRepositoryPersistsGeneratedAndOverrides() async throws {
        let root = tempRoot()
        let seeds = TestData.seedQuestions()
        let repo1 = QuestionRepository(store: FileStore(root: root), seeds: seeds)
        var generated = seeds[0]
        generated.id = "gen-01"
        generated.origin = .generated(model: "claude-sonnet-5", promptVersion: "gen-1")
        await repo1.add([generated])
        await repo1.retire(seeds[1].id, reason: "superseded")
        await repo1.setEnabled(seeds[2].id, false)

        let repo2 = QuestionRepository(store: FileStore(root: root), seeds: seeds)
        let all = await repo2.all()
        #expect(all.contains { $0.id == "gen-01" })
        #expect(all.first { $0.id == seeds[1].id }?.retiredReason == "superseded")
        let active = await repo2.active()
        #expect(!active.contains { $0.id == seeds[2].id })
    }

    @Test func conceptRepositoryPersistsConceptsAndStates() async throws {
        let root = tempRoot()
        let seeds = TestData.seedQuestions()
        let repo1 = ConceptRepository(store: FileStore(root: root), seeds: seeds)
        let concepts = await repo1.all()
        #expect(concepts.count == 31)
        let state = ConceptState(conceptId: concepts[0].id, stability: 10, difficulty: 5,
                                 due: TestData.clock.now, reps: 1, lapses: 0,
                                 lastReview: TestData.clock.now, phase: .review)
        await repo1.setState(state)

        let repo2 = ConceptRepository(store: FileStore(root: root), seeds: seeds)
        #expect(await repo2.all().count == 31)
        #expect(await repo2.states()[concepts[0].id] == state)
    }

    @Test func eventLogChainVerifiesAndDetectsTampering() async throws {
        let root = tempRoot()
        let log1 = EventLog(store: FileStore(root: root))
        for i in 0..<3 {
            let e = ReviewEvent(id: UUID(), questionId: "pdpa-0\(i)", sessionId: UUID(),
                                shownAt: TestData.clock.now, answeredAt: TestData.clock.now,
                                activeSeconds: 30, confidence: .sure, grader: .selfGraded,
                                rubricHits: [0], conceptRatings: ["pdpa-0\(i)": .good],
                                overridden: false, disputed: false)
            _ = await log1.append(e)
        }
        #expect(await log1.verifyChain())
        #expect(await log1.all().count == 3)

        // A fresh instance reloads from disk and verifies the same chain.
        let log2 = EventLog(store: FileStore(root: root))
        #expect(await log2.all() == log1.all())
        #expect(await log2.verifyChain())

        // Editing one line breaks the chain.
        let url = root.appendingPathComponent("events.jsonl")
        var text = try String(contentsOf: url, encoding: .utf8)
        text = text.replacingOccurrences(of: "\"active_seconds\":30", with: "\"active_seconds\":999")
        try text.write(to: url, atomically: true, encoding: .utf8)
        let log3 = EventLog(store: FileStore(root: root))
        #expect(!(await log3.verifyChain()))
    }

    // W1FIX #4: one corrupt line must not lose the rest of the history; the chain then reports broken.
    @Test func eventLogSkipsACorruptLineKeepsTheRestAndFailsVerify() async throws {
        let root = tempRoot()
        let log1 = EventLog(store: FileStore(root: root))
        for i in 0..<3 {
            _ = await log1.append(ReviewEvent(id: UUID(), questionId: "pdpa-0\(i)", sessionId: UUID(),
                                              shownAt: TestData.clock.now, answeredAt: TestData.clock.now,
                                              activeSeconds: 30, confidence: .sure, grader: .selfGraded,
                                              rubricHits: [0], conceptRatings: ["pdpa-0\(i)": .good],
                                              overridden: false, disputed: false))
        }
        let url = root.appendingPathComponent("events.jsonl")
        var lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
        lines[1] = "{not json"
        try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)

        let log2 = EventLog(store: FileStore(root: root))
        #expect(await log2.all().map(\.questionId) == ["pdpa-00", "pdpa-02"])
        #expect(!(await log2.verifyChain()))
    }

    @Test func appendAfterATornLastLineStartsANewLine() async throws {
        let root = tempRoot()
        _ = FileStore(root: root)   // creates the directory
        let url = root.appendingPathComponent("events.jsonl")
        try "{\"torn".write(to: url, atomically: true, encoding: .utf8)
        let log1 = EventLog(store: FileStore(root: root))
        _ = await log1.append(ReviewEvent(id: UUID(), questionId: "pdpa-01", sessionId: UUID(),
                                          shownAt: TestData.clock.now, answeredAt: TestData.clock.now,
                                          activeSeconds: 30, confidence: .sure, grader: .selfGraded,
                                          rubricHits: [0], conceptRatings: ["pdpa-01": .good],
                                          overridden: false, disputed: false))
        let log2 = EventLog(store: FileStore(root: root))
        #expect(await log2.all().map(\.questionId) == ["pdpa-01"])
    }

    @Test func sessionLogLastRecordPerIdWins() async throws {
        let root = tempRoot()
        let log1 = SessionLog(store: FileStore(root: root))
        let rec = await log1.start(mode: .daily, at: TestData.clock.now)
        await log1.finish(rec.id, completed: true, at: TestData.clock.now.addingTimeInterval(600),
                          questionIds: ["pdpa-01", "pdpa-02"])

        let log2 = SessionLog(store: FileStore(root: root))
        let all = await log2.all()
        #expect(all.count == 1)
        #expect(all[0].completed)
        #expect(all[0].questionIds == ["pdpa-01", "pdpa-02"])
        #expect(all[0].activeMinutes == 10)
    }

    @Test func sourceRepositoryPersistsUserSourcesAndPassages() async throws {
        let root = tempRoot()
        let repo1 = SourceRepository(store: FileStore(root: root), seedRegistryURL: TestData.seedRegistryURL)
        let s = Source(id: "user-1", title: "My notes", shortName: "Notes", type: .ownNotes,
                       asAt: TestData.clock.now, addedAt: TestData.clock.now)
        let p = Passage(id: "user-1#p1", sourceId: "user-1", locator: "p 1", text: "some text")
        await repo1.add(s, passages: [p])

        let repo2 = SourceRepository(store: FileStore(root: root), seedRegistryURL: TestData.seedRegistryURL)
        let sources = await repo2.sources()
        #expect(sources.count == 10)   // 9 seed + 1 user
        #expect(await repo2.passages(sourceId: "user-1") == [p])
        #expect(await repo2.passage(id: "user-1#p1") == p)

        await repo2.remove("user-1")
        let repo3 = SourceRepository(store: FileStore(root: root), seedRegistryURL: TestData.seedRegistryURL)
        #expect(await repo3.sources().count == 9)
        #expect(await repo3.passages(sourceId: "user-1").isEmpty)
    }

    @Test func nuggetRepositoryPersists() async throws {
        let root = tempRoot()
        let repo1 = NuggetRepository(store: FileStore(root: root))
        let n = Nugget(id: "n1", whatHappened: "x", whatWorked: "y",
                       tags: NuggetTags(), anonymisation: AnonymisationOptions(), createdAt: TestData.clock.now)
        try await repo1.add(n)

        let repo2 = NuggetRepository(store: FileStore(root: root))
        #expect(await repo2.all() == [n])
        var updated = n
        updated.whatWorked = "z"
        try await repo2.update(updated)
        let repo3 = NuggetRepository(store: FileStore(root: root))
        #expect(await repo3.all().first?.whatWorked == "z")
        try await repo3.delete("n1")
        let repo4 = NuggetRepository(store: FileStore(root: root))
        #expect(await repo4.all().isEmpty)
    }

    /// A failed write throws and leaves memory unchanged, so the UI never reports a save that didn't happen.
    @Test func nuggetWriteFailureThrowsAndKeepsState() async throws {
        let root = tempRoot()
        let repo = NuggetRepository(store: FileStore(root: root))
        let n = Nugget(id: "n1", whatHappened: "", whatWorked: "One sentence.", caveats: "Only my view",
                       tags: NuggetTags(), anonymisation: AnonymisationOptions(), createdAt: TestData.clock.now)
        await repo.setFailWritesForTesting(true)
        await #expect(throws: NuggetRepository.WriteFailed.self) { try await repo.add(n) }
        #expect(await repo.all().isEmpty)
        await repo.setFailWritesForTesting(false)
        try await repo.add(n)
        #expect(await NuggetRepository(store: FileStore(root: root)).all().first?.caveats == "Only my view")
    }

    @Test func matterRepositoryPersistsEverythingExceptAliasesTheSameWay() async throws {
        let root = tempRoot()
        let repo1 = MatterRepository(store: FileStore(root: root))
        let m = Matter(id: "m1", codename: "Project Falcon")
        await repo1.upsert(m)
        await repo1.setAliases([AliasEntry(realName: "Acme Holdings", placeholder: "Project Falcon")])
        let turn = DebriefTurn(role: .user, text: Redactor.redact("hi", aliases: [], extraTerms: [], keepOriginal: []).redacted,
                               at: TestData.clock.now)
        let d = Debrief(id: "d1", matterId: "m1", turns: [turn], createdAt: TestData.clock.now, keepTranscript: true)
        await repo1.saveDebrief(d)
        let t = ToCheckItem(id: "t1", claim: "claim", quote: "quote", createdAt: TestData.clock.now)
        await repo1.upsertToCheck(t)

        let repo2 = MatterRepository(store: FileStore(root: root))
        #expect(await repo2.matters() == [m])
        #expect(await repo2.aliases().count == 1)
        #expect(await repo2.debriefs() == [d])
        #expect(await repo2.toCheck() == [t])

        await repo2.deleteDebrief("d1")
        let repo3 = MatterRepository(store: FileStore(root: root))
        #expect(await repo3.debriefs().isEmpty)
    }

    @Test func settingsRepositoryPersistsSettingsAcksAndQuests() async throws {
        let root = tempRoot()
        let repo1 = SettingsRepository(store: FileStore(root: root))
        await repo1.update { $0.weeklyTargetDays = 3 }
        await repo1.acknowledge(at: TestData.clock.now)
        let qs = QuestState(weekStart: TestData.clock.now, quests: [])
        await repo1.setQuestState(qs)

        let repo2 = SettingsRepository(store: FileStore(root: root))
        #expect(await repo2.settings().weeklyTargetDays == 3)
        #expect(await repo2.currentAck()?.acknowledgedAt == TestData.clock.now)
        #expect(await repo2.questState() == qs)
    }

    // MARK: - Backup

    @Test func backupExportHasNoAliasesAndRestoreGivesEqualEvents() async throws {
        let r = TestData.repositories()
        for i in 0..<3 {
            let e = ReviewEvent(id: UUID(), questionId: "pdpa-0\(i)", sessionId: UUID(),
                                shownAt: TestData.clock.now, answeredAt: TestData.clock.now,
                                activeSeconds: 30, confidence: .sure, grader: .selfGraded,
                                rubricHits: [0], conceptRatings: ["pdpa-0\(i)": .good],
                                overridden: false, disputed: false)
            _ = await r.events.append(e)
        }
        await r.matters.setAliases([AliasEntry(realName: "Real Client Pte Ltd", placeholder: "Project Falcon")])

        let data = try await BackupBundle.export(r)
        let json = String(decoding: data, as: UTF8.self)
        #expect(!json.contains("Real Client"))
        #expect(!json.contains("alias"))

        let empty = TestData.repositories()
        try await BackupBundle.restore(data, into: empty)
        #expect(await empty.events.all() == r.events.all())
        #expect(await empty.events.verifyChain())
        #expect(await empty.matters.aliases().isEmpty)
    }

    // MARK: - Demo data

    @Test func demoSeedAllProducesAVerifiedChainAndOnboardedSettings() async throws {
        let r = TestData.repositories()
        await DemoData.seedAll(into: r, now: TestData.clock.now)
        #expect(await r.events.verifyChain())
        #expect(await r.settings.settings().onboarded)
    }

    @Test func demoSeedAllBuildsAFreshnessMixAndAConfidentlyWrongPair() async throws {
        let r = TestData.repositories()
        await DemoData.seedAll(into: r, now: TestData.clock.now)
        let states = await r.concepts.states()
        #expect(states.count > 20)   // most of the 31 seed concepts got some history

        let events = await r.events.all()
        let confidentlyWrong = events.filter { e in
            e.confidence == .sure && e.conceptRatings.values.contains(.again)
        }
        #expect(confidentlyWrong.count == 2)

        let yesterday = TestData.clock.calendar.date(byAdding: .day, value: -1, to: TestData.clock.now)!
        for e in confidentlyWrong {
            #expect(TestData.clock.calendar.isDate(e.answeredAt, inSameDayAs: yesterday))
        }
    }
}
