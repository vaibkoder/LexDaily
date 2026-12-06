import Foundation
@testable import LexCore

/// C4 test fixtures. Short fake keys only (`sk-ant-test`): the pre-commit wall blocks real-looking ones.
enum AIFixtures {
    static let fakeKey = "sk-ant-test"
    static let now = TestData.clock.now

    static func source(type: SourceType = .statute, monthsOld: Int = 2) -> Source {
        let asAt = Calendar(identifier: .gregorian).date(byAdding: .month, value: -monthsOld, to: now)!
        return Source(id: "test-act", title: "Test Act (client copy)", shortName: "Test Act", type: type,
                      asAt: asAt, domains: ["Data protection"], addedAt: asAt)
    }

    static let passages = [
        Passage(id: "test-act#s-26", sourceId: "test-act", locator: "s 26",
                text: "An organisation must not transfer personal data to a country outside Singapore except in "
                    + "accordance with requirements prescribed under this Act, so that the recipient provides "
                    + "a comparable standard of protection."),
        Passage(id: "test-act#s-24", sourceId: "test-act", locator: "s 24",
                text: "An organisation must protect personal data in its possession or under its control by "
                    + "making reasonable security arrangements to prevent unauthorised access."),
    ]

    static let concept = Concept(id: "test-act-c-1", statement: "Overseas transfers need comparable protection.",
                                 domain: "Data protection", topic: "Transfer limitation", jurisdiction: "SG",
                                 passageIds: ["test-act#s-26"], sourceIds: ["test-act"], status: .active)

    static func turns(_ texts: [(DebriefRole, String)]) -> [DebriefTurn] {
        texts.map { DebriefTurn(role: $0.0, text: .trusted($0.1), at: now) }
    }

    static func request(context: [String] = []) -> LLMRequest {
        LLMRequest(system: "SYS", cachedContext: context.map(RedactedText.trusted), user: .trusted("U"),
                   output: OutputSchema(name: "t", schema: AIPrompt.object(["x": AIPrompt.string])),
                   maxTokens: 800, promptVersion: "test-1")
    }

    /// LiveAITests run only when the user exported LEX_LIVE_AI=1 and ANTHROPIC_API_KEY.
    static var liveEnabled: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["LEX_LIVE_AI"] == "1" && !(env["ANTHROPIC_API_KEY"] ?? "").isEmpty
    }

    /// True once C3's real wall has merged (it rejects TestData.badQuestion).
    static var wallIsReal: Bool { !GroundingWall.schemaErrors(TestData.badQuestion).isEmpty }
}

/// An LLM that answers from a closure.
struct AIScriptedLLM: LLMClient {
    let respond: @Sendable (LLMRequest) throws -> JSONValue
    func run(_ req: LLMRequest) async throws -> JSONValue { try respond(req) }
}

/// Records calls and replays canned HTTP responses for AnthropicClient's transport seam.
final class AITransportStub: @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [Result<(Int, String), URLError>]
    private(set) var requests: [URLRequest] = []
    private(set) var sleeps = 0

    init(_ replies: [Result<(Int, String), URLError>]) { self.replies = replies }

    var client: AnthropicClient { client(key: AIFixtures.fakeKey) }

    func client(key: String?) -> AnthropicClient {
        AnthropicClient(keys: InMemoryKeyStore(key), transport: { try self.reply($0) }, sleep: { _ in self.slept() })
    }

    func deepSeekClient(key: String?) -> DeepSeekClient {
        DeepSeekClient(keys: InMemoryKeyStore(key), transport: { try self.reply($0) }, sleep: { _ in self.slept() })
    }

    private func slept() { lock.lock(); sleeps += 1; lock.unlock() }

    private func reply(_ r: URLRequest) throws -> (Data, URLResponse) {
        lock.lock(); defer { lock.unlock() }
        requests.append(r)
        switch replies.removeFirst() {
        case let .failure(e): throw e
        case let .success((status, body)):
            let http = HTTPURLResponse(url: r.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            return (Data(body.utf8), http)
        }
    }

    static func completion(_ text: String, finish: String = "stop") -> String {
        let escaped = String(decoding: try! JSONEncoder().encode(text), as: UTF8.self)
        return #"{"choices":[{"message":{"role":"assistant","content":\#(escaped)},"finish_reason":"\#(finish)"}]}"#
    }

    static func message(_ text: String) -> String {
        let escaped = String(decoding: try! JSONEncoder().encode(text), as: UTF8.self)
        return #"{"content":[{"type":"text","text":\#(escaped)}],"stop_reason":"end_turn"}"#
    }
}
