import Foundation

/// Decodes the seeds once and hands them to the question and concept repositories.
public struct Repositories: Sendable {
    public let questions: QuestionRepository
    public let concepts: ConceptRepository
    public let events: EventLog
    public let sessions: SessionLog
    public let sources: SourceRepository
    public let nuggets: NuggetRepository
    public let matters: MatterRepository
    public let settings: SettingsRepository
    /// The user's vetting verdicts (recorded only; never changes what's served).
    public let vetting: VetRepository

    public init(questions: QuestionRepository, concepts: ConceptRepository, events: EventLog,
                sessions: SessionLog, sources: SourceRepository, nuggets: NuggetRepository,
                matters: MatterRepository, settings: SettingsRepository, vetting: VetRepository) {
        self.questions = questions
        self.concepts = concepts
        self.events = events
        self.sessions = sessions
        self.sources = sources
        self.nuggets = nuggets
        self.matters = matters
        self.settings = settings
        self.vetting = vetting
    }

    /// A seed file that fails to decode contributes [] and an NSLog line.
    public static func make(store: FileStore, seedQuestionURLs: [URL], seedRegistryURL: URL?) -> Repositories {
        let seeds = seedQuestionURLs.flatMap(decodeSeeds)
        return Repositories(
            questions: QuestionRepository(store: store, seeds: seeds),
            concepts: ConceptRepository(store: store, seeds: seeds),
            events: EventLog(store: store),
            sessions: SessionLog(store: store),
            sources: SourceRepository(store: store, seedRegistryURL: seedRegistryURL),
            nuggets: NuggetRepository(store: store),
            matters: MatterRepository(store: store),
            settings: SettingsRepository(store: store),
            vetting: VetRepository(store: store))
    }

    static func decodeSeeds(_ url: URL) -> [Question] {
        do {
            return try JSONCoding.decoder.decode([Question].self, from: Data(contentsOf: url))
        } catch {
            NSLog("[Store] seed decode failed for %@: %@", url.lastPathComponent, String(describing: error))
            return []
        }
    }
}
