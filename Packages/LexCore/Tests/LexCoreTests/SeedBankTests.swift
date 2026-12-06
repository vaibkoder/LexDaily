import Foundation
import Testing
@testable import LexCore

@Suite struct SeedBankTests {
    @Test func seedsDecodeUnchanged() {
        let qs = TestData.seedQuestions()
        #expect(qs.count == 31)
        #expect(Set(qs.map(\.id)).count == 31)
        #expect(qs.filter { $0.domain == "Data protection" }.count == 11)
        #expect(qs.filter { $0.domain == "Intellectual property" }.count == 20)
        #expect(qs.allSatisfy { $0.origin == nil && $0.conceptIds == nil })
        #expect(qs.filter { $0.format == .clauseClinic }.allSatisfy { $0.clause != nil })
        #expect(qs.filter { $0.options != nil }.allSatisfy { $0.answerIndex != nil })
    }

    /// The public seed bank cites only public primary sources and regulator guidance: no textbooks, no own notes.
    @Test func seedsCiteOnlyRegisteredPublicSources() async {
        let repo = SourceRepository(store: FileStore(root: URL(fileURLWithPath: "/dev/null")),
                                    seedRegistryURL: TestData.seedRegistryURL)
        let sources = await repo.sources()
        let ids = Set(sources.map(\.id))
        #expect(sources.allSatisfy { $0.type == .statute || $0.type == .guidance })
        #expect(TestData.seedQuestions().allSatisfy { q in q.citations.allSatisfy { ids.contains($0.source) } })
    }

    @Test func seedDomainsMapToAreas() {
        let keys = Set(TestData.seedQuestions().map { Taxonomy.areaKey(forDomain: $0.domain) })
        #expect(keys == ["data-protection", "ip"])
        #expect(Taxonomy.areaKey(forDomain: "Practice") == nil)
        #expect(Taxonomy.areas.count == 10)
        #expect(Taxonomy.defaultAreaKeys.count == 8)
        #expect(!Taxonomy.defaultAreaKeys.contains("gambling"))
        #expect(Taxonomy.name(forKey: "ip") == "Intellectual property")
    }

    @Test func registryDecodesNineSeedSources() async {
        let repo = SourceRepository(store: FileStore(root: URL(fileURLWithPath: "/dev/null")),
                                    seedRegistryURL: TestData.seedRegistryURL)
        let sources = await repo.sources()
        #expect(sources.count == 9)
        #expect(sources.allSatisfy { $0.isSeed && $0.jurisdiction == "SG" && $0.addedAt == $0.asAt })
        let byId = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
        #expect(byId["ca-2021"]?.type == .statute)
        #expect(byId["pdpc-kc"]?.type == .guidance)
        #expect(byId["pdpa-act"]?.domains == ["Data protection"])
        let asAt = byId["pdpa-act"].map { Calendar.utc.dateComponents([.year, .month, .day], from: $0.asAt) }
        #expect(asAt?.year == 2026 && asAt?.month == 9 && asAt?.day == 24)
    }

    @Test func repositoriesSeedQuestionsAndConcepts() async {
        let r = TestData.repositories()
        #expect(await r.questions.all().count == 31)
        #expect(await r.questions.active().count == 31)
        let concepts = await r.concepts.all()
        #expect(concepts.count == 31)
        #expect(Set(concepts.map(\.id)) == Set(TestData.seedQuestions().map(\.id)))
        #expect(concepts.allSatisfy { $0.status == .active && !$0.sourceIds.isEmpty })
        #expect(await r.sources.sources().count == 9)
    }

    @Test func badSeedURLDecodesToEmpty() {
        let r = Repositories.decodeSeeds(TestData.repoRoot.appendingPathComponent("no-such-file.json"))
        #expect(r.isEmpty)
    }

    @Test func demoSeedAllOnboardsAndAcknowledges() async {
        let r = TestData.repositories()
        await DemoData.seedAll(into: r, now: TestData.clock.now)
        let s = await r.settings.settings()
        #expect(s.onboarded)
        #expect(s.areas == Taxonomy.defaultAreaKeys)
        #expect(await r.settings.currentAck()?.acknowledgedAt == TestData.clock.now)
    }
}

extension Calendar {
    static var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
}
