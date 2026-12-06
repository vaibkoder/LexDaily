import Foundation

/// Arbitrary JSON (LLM output and output schemas). Object keys are dictionary keys, so JSONCoding's
/// snake_case strategies leave them unchanged (pinned by JSONValueTests).
public enum JSONValue: Sendable, Hashable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null
}

extension JSONValue: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let b = try? c.decode(Bool.self) {
            self = .bool(b)
        } else if let n = try? c.decode(Double.self) {
            self = .number(n)
        } else if let s = try? c.decode(String.self) {
            self = .string(s)
        } else if let a = try? c.decode([JSONValue].self) {
            self = .array(a)
        } else if let o = try? c.decode([String: JSONValue].self) {
            self = .object(o)
        } else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "not a JSON value")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case let .bool(b): try c.encode(b)
        case let .number(n): try c.encode(n)
        case let .string(s): try c.encode(s)
        case let .array(a): try c.encode(a)
        case let .object(o): try c.encode(o)
        }
    }
}

/// AI/ModelConfig.swift (C4) maps `.main` → "claude-sonnet-5".
public enum ModelTier: String, Codable, Sendable, Hashable, CaseIterable { case main }

public struct OutputSchema: Codable, Sendable, Hashable {
    public var name: String
    public var schema: JSONValue

    public init(name: String, schema: JSONValue) {
        self.name = name
        self.schema = schema
    }
}

public struct LLMRequest: Codable, Sendable, Hashable {
    public var tier: ModelTier
    public var system: String
    public var cachedContext: [RedactedText]
    public var user: RedactedText
    public var output: OutputSchema
    public var maxTokens: Int
    public var promptVersion: String

    public init(tier: ModelTier = .main, system: String, cachedContext: [RedactedText] = [],
                user: RedactedText, output: OutputSchema, maxTokens: Int, promptVersion: String) {
        self.tier = tier
        self.system = system
        self.cachedContext = cachedContext
        self.user = user
        self.output = output
        self.maxTokens = maxTokens
        self.promptVersion = promptVersion
    }
}

public protocol LLMClient: Sendable {
    func run(_ req: LLMRequest) async throws -> JSONValue
}

public enum AIError: Error, Equatable, Sendable {
    case noKey, acknowledgementLapsed, offline, rateLimited, server(String), badOutput(String)
}

/// Always throws `.offline`; AppServices uses it for `-noAI`.
public struct OfflineLLM: LLMClient {
    public init() {}

    public func run(_ req: LLMRequest) async throws -> JSONValue { throw AIError.offline }
}
