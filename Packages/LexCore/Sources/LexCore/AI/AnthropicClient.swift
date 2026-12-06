import Foundation

/// The only LLMClient that talks to api.anthropic.com (§7). The key is never logged, in any configuration:
/// it goes into one header and nowhere else, and is scrubbed from any error text.
public struct AnthropicClient: LLMClient {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias Sleep = @Sendable (TimeInterval) async throws -> Void

    private let keys: any KeyStore
    private let transport: Transport
    private let sleep: Sleep

    public init(keys: any KeyStore) {
        self.init(keys: keys,
                  transport: { try await URLSession.shared.data(for: $0) },
                  sleep: { try await Task.sleep(for: .seconds($0)) })
    }

    init(keys: any KeyStore, transport: @escaping Transport, sleep: @escaping Sleep) {
        self.keys = keys
        self.transport = transport
        self.sleep = sleep
    }

    public func run(_ req: LLMRequest) async throws -> JSONValue {
        guard let key = keys.apiKey(for: .anthropic)?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty
        else { throw AIError.noKey }
        let request = try Self.urlRequest(for: req, key: key)
        var (data, status, retryAfter) = try await send(request)
        if Self.retryable(status) {
            try await sleep(min(max(retryAfter ?? 1, 0), 10))
            (data, status, retryAfter) = try await send(request)
        }
        NSLog("%@", "[AI] \(req.promptVersion) HTTP \(status)")
        guard status == 200 else { throw Self.error(status: status, body: data, key: key) }
        return try Self.parse(data)
    }

    // MARK: Request (§7 golden shape)

    static func body(for req: LLMRequest) -> JSONValue {
        var system: [JSONValue] = [.object(["type": .string("text"), "text": .string(req.system)])]
        if !req.cachedContext.isEmpty {
            system.append(.object([
                "type": .string("text"),
                "text": .string(req.cachedContext.map(\.value).joined(separator: "\n\n")),
                "cache_control": .object(["type": .string("ephemeral")]),
            ]))
        }
        return .object([
            "model": .string(ModelConfig.model(for: req.tier)),
            "max_tokens": .number(Double(req.maxTokens)),
            "system": .array(system),
            "messages": .array([.object([
                "role": .string("user"),
                "content": .array([.object(["type": .string("text"), "text": .string(req.user.value)])]),
            ])]),
            "output_config": .object(["format": .object([
                "type": .string("json_schema"), "schema": req.output.schema,
            ])]),
        ])
    }

    static func urlRequest(for req: LLMRequest, key: String) throws -> URLRequest {
        var r = URLRequest(url: ModelConfig.endpoint, timeoutInterval: ModelConfig.timeout)
        r.httpMethod = "POST"
        r.setValue(key, forHTTPHeaderField: "x-api-key")
        r.setValue(ModelConfig.apiVersion, forHTTPHeaderField: "anthropic-version")
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        r.httpBody = try encoder.encode(body(for: req))
        return r
    }

    // MARK: Response

    private func send(_ r: URLRequest) async throws -> (Data, Int, TimeInterval?) {
        do {
            let (data, response) = try await transport(r)
            guard let http = response as? HTTPURLResponse else { throw AIError.server("no HTTP response") }
            let retryAfter = http.value(forHTTPHeaderField: "retry-after").flatMap(TimeInterval.init)
            return (data, http.statusCode, retryAfter)
        } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw AIError.offline
        }
    }

    static func retryable(_ status: Int) -> Bool { status == 429 || (500...599).contains(status) }

    private struct ErrorBody: Decodable { struct Detail: Decodable { var type: String?; var message: String? }; var error: Detail? }
    private struct MessageBody: Decodable {
        struct Block: Decodable { var type: String; var text: String? }
        var content: [Block]; var stop_reason: String?
    }

    static func error(status: Int, body: Data, key: String) -> AIError {
        if status == 429 { return .rateLimited }
        let detail = (try? JSONDecoder().decode(ErrorBody.self, from: body))?.error
        let text = ["HTTP \(status)", detail?.type, detail?.message].compactMap { $0 }.joined(separator: " ")
        return .server(text.replacingOccurrences(of: key, with: "[key]"))
    }

    static func parse(_ data: Data) throws -> JSONValue {
        guard let msg = try? JSONDecoder().decode(MessageBody.self, from: data) else {
            throw AIError.badOutput("unreadable response")
        }
        if msg.stop_reason == "refusal" { throw AIError.badOutput("refusal") }
        guard let text = msg.content.first(where: { $0.type == "text" })?.text else {
            throw AIError.badOutput("no text block")
        }
        guard let json = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) else {
            throw AIError.badOutput("not JSON (stop_reason \(msg.stop_reason ?? "none"))")
        }
        return json
    }
}
