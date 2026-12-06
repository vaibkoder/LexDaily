import Foundation

/// The opt-in second provider (ADR-0003): api.deepseek.com chat completions in JSON mode. DeepSeek has no
/// JSON-schema output, so the schema rides in the system prompt and every caller's decode + grounding
/// checks stay the real wall. The key goes into one header and is scrubbed from any error text.
public struct DeepSeekClient: LLMClient {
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
        guard let key = keys.apiKey(for: .deepseek)?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty
        else { throw AIError.noKey }
        let request = try Self.urlRequest(for: req, key: key)
        var (data, status) = try await send(request)
        // Retry once on overload/rate limit, and once on the empty body DeepSeek documents for JSON mode.
        if Self.retryable(status) || (status == 200 && Self.isEmpty(data)) {
            try await sleep(1)
            (data, status) = try await send(request)
        }
        NSLog("%@", "[AI] deepseek \(req.promptVersion) HTTP \(status)")
        guard status == 200 else { throw Self.error(status: status, body: data, key: key) }
        return try Self.parse(data)
    }

    // MARK: Request

    static func systemPrompt(for req: LLMRequest) -> String {
        var parts = [req.system]
        if !req.cachedContext.isEmpty { parts.append(req.cachedContext.map(\.value).joined(separator: "\n\n")) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let schema = (try? encoder.encode(req.output.schema)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        parts.append("Reply with one JSON object only, no prose, matching this JSON Schema:\n\(schema)")
        return parts.joined(separator: "\n\n")
    }

    static func body(for req: LLMRequest) -> JSONValue {
        .object([
            "model": .string(ModelConfig.deepSeekModel),
            "max_tokens": .number(Double(req.maxTokens)),
            "messages": .array([
                .object(["role": .string("system"), "content": .string(systemPrompt(for: req))]),
                .object(["role": .string("user"), "content": .string(req.user.value)]),
            ]),
            "response_format": .object(["type": .string("json_object")]),
            "thinking": .object(["type": .string("disabled")]),
            "stream": .bool(false),
        ])
    }

    static func urlRequest(for req: LLMRequest, key: String) throws -> URLRequest {
        var r = URLRequest(url: ModelConfig.deepSeekEndpoint, timeoutInterval: ModelConfig.timeout)
        r.httpMethod = "POST"
        r.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        r.httpBody = try encoder.encode(body(for: req))
        return r
    }

    // MARK: Response

    private func send(_ r: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, response) = try await transport(r)
            guard let http = response as? HTTPURLResponse else { throw AIError.server("no HTTP response") }
            return (data, http.statusCode)
        } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw AIError.offline
        }
    }

    static func retryable(_ status: Int) -> Bool { status == 429 || (500...599).contains(status) }

    private struct ErrorBody: Decodable { struct Detail: Decodable { var message: String? }; var error: Detail? }
    private struct CompletionBody: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { var content: String? }
            var message: Message; var finish_reason: String?
        }
        var choices: [Choice]
    }

    static func isEmpty(_ data: Data) -> Bool {
        let content = (try? JSONDecoder().decode(CompletionBody.self, from: data))?.choices.first?.message.content
        return (content ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func error(status: Int, body: Data, key: String) -> AIError {
        if status == 429 { return .rateLimited }
        let message = (try? JSONDecoder().decode(ErrorBody.self, from: body))?.error?.message
        let hint = status == 402 ? "insufficient balance" : nil
        let text = ["HTTP \(status)", hint, message].compactMap { $0 }.joined(separator: " ")
        return .server(text.replacingOccurrences(of: key, with: "[key]"))
    }

    static func parse(_ data: Data) throws -> JSONValue {
        guard let body = try? JSONDecoder().decode(CompletionBody.self, from: data), let choice = body.choices.first
        else { throw AIError.badOutput("unreadable response") }
        guard let text = choice.message.content, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { throw AIError.badOutput("empty content") }
        guard let json = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) else {
            throw AIError.badOutput("not JSON (finish_reason \(choice.finish_reason ?? "none"))")
        }
        return json
    }
}
