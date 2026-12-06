import Foundation
@testable import LexCore

/// Shared test data (W0b). Module owners add their own fixtures in their own test files.
enum TestData {
    /// Repo root, from this file's path: Packages/LexCore/Tests/LexCoreTests/TestData.swift.
    static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static let seedQuestionURLs: [URL] = ["pdpa", "ip"].map {
        repoRoot.appendingPathComponent("data/questions/\($0).json")
    }

    static let seedRegistryURL: URL = repoRoot.appendingPathComponent("data/sources.json")

    /// All 50 seed questions (PDPA then IP). Crashes the test run if a bank doesn't decode.
    static func seedQuestions() -> [Question] {
        seedQuestionURLs.flatMap { url in
            try! JSONCoding.decoder.decode([Question].self, from: Data(contentsOf: url))
        }
    }

    /// Monday 28 Sep 2026, 09:00 Asia/Singapore.
    static let monday0900: Date = {
        var c = DateComponents()
        c.year = 2026; c.month = 9; c.day = 28; c.hour = 9
        c.timeZone = TimeZone(identifier: "Asia/Singapore")
        return Calendar(identifier: .gregorian).date(from: c)!
    }()

    static let clock = FixedClock(monday0900)

    /// A seed copy with a 5-word anchor and only 2 rubric points: the real wall (C3) must reject it.
    /// C4's wall-dependent tests are skipped while `GroundingWall.schemaErrors(badQuestion)` is empty.
    static var badQuestion: Question {
        var q = seedQuestions()[0]
        q.id = "bad-01"
        q.rubric = Array(q.rubric.prefix(2))
        q.citations[0].anchor = "take appropriate steps to ascertain"
        return q
    }

    /// Repositories over the real seed files, with an unused temp root.
    static func repositories() -> Repositories {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lexcore-tests-\(UUID().uuidString)")
        return Repositories.make(store: FileStore(root: root), seedQuestionURLs: seedQuestionURLs,
                                 seedRegistryURL: seedRegistryURL)
    }
}
