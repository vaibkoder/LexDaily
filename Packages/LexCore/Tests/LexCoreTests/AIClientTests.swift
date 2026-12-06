import Foundation
import Testing
@testable import LexCore

@Suite struct AIClientTests {
    private func decode(_ data: Data?) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: try #require(data))
    }

    @Test func goldenRequestBodyWithCachedContext() throws {
        let req = AIFixtures.request(context: ["P1", "P2"])
        let r = try AnthropicClient.urlRequest(for: req, key: AIFixtures.fakeKey)
        let expected: JSONValue = .object([
            "model": .string("claude-sonnet-5"),
            "max_tokens": .number(800),
            "system": .array([
                .object(["type": .string("text"), "text": .string("SYS")]),
                .object(["type": .string("text"), "text": .string("P1\n\nP2"),
                         "cache_control": .object(["type": .string("ephemeral")])]),
            ]),
            "messages": .array([.object([
                "role": .string("user"),
                "content": .array([.object(["type": .string("text"), "text": .string("U")])]),
            ])]),
            "output_config": .object(["format": .object([
                "type": .string("json_schema"),
                "schema": .object([
                    "type": .string("object"),
                    "properties": .object(["x": .object(["type": .string("string")])]),
                    "required": .array([.string("x")]),
                    "additionalProperties": .bool(false),
                ]),
            ])]),
        ])
        #expect(try decode(r.httpBody) == expected)

        let raw = String(decoding: try #require(r.httpBody), as: UTF8.self)
        #expect(raw.contains(#""max_tokens":800,"#))
        #expect(!raw.contains(AIFixtures.fakeKey))
        #expect(r.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(r.httpMethod == "POST")
        #expect(r.timeoutInterval == 60)
        #expect(r.value(forHTTPHeaderField: "x-api-key") == AIFixtures.fakeKey)
        #expect(r.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        #expect(r.value(forHTTPHeaderField: "content-type") == "application/json")
        #expect(r.value(forHTTPHeaderField: "anthropic-beta") == nil)
    }

    @Test func cachedBlockIsOmittedWithoutContext() throws {
        let r = try AnthropicClient.urlRequest(for: AIFixtures.request(), key: AIFixtures.fakeKey)
        guard case let .object(body) = try decode(r.httpBody), case let .array(system)? = body["system"] else {
            Issue.record("no system array"); return
        }
        #expect(system == [.object(["type": .string("text"), "text": .string("SYS")])])
        #expect(!String(decoding: r.httpBody!, as: UTF8.self).contains("cache_control"))
    }

    @Test func retriesOnceOnOverloadThenParsesTheFirstTextBlock() async throws {
        let stub = AITransportStub([.success((529, #"{"error":{"type":"overloaded_error"}}"#)),
                                    .success((200, AITransportStub.message(#"{"ok":true}"#)))])
        let out = try await stub.client.run(AIFixtures.request())
        #expect(out == .object(["ok": .bool(true)]))
        #expect(stub.requests.count == 2 && stub.sleeps == 1)
    }

    @Test func mapsErrorsWithoutLeakingTheKey() async throws {
        let echo = #"{"error":{"type":"authentication_error","message":"invalid x-api-key sk-ant-test"}}"#
        let auth = AITransportStub([.success((401, echo))])
        do {
            _ = try await auth.client.run(AIFixtures.request())
            Issue.record("expected an error")
        } catch let AIError.server(text) {
            #expect(text.contains("401") && text.contains("authentication_error"))
            #expect(!text.contains(AIFixtures.fakeKey))
        }
        #expect(auth.requests.count == 1)   // 4xx is not retried

        let limited = AITransportStub([.success((429, "{}")), .success((429, "{}"))])
        await #expect(throws: AIError.rateLimited) { try await limited.client.run(AIFixtures.request()) }
        #expect(limited.requests.count == 2)

        let offline = AITransportStub([.failure(URLError(.notConnectedToInternet))])
        await #expect(throws: AIError.offline) { try await offline.client.run(AIFixtures.request()) }

        let noKey = AITransportStub([])
        await #expect(throws: AIError.noKey) { try await noKey.client(key: nil).run(AIFixtures.request()) }
        #expect(noKey.requests.isEmpty)

        let prose = AITransportStub([.success((200, AITransportStub.message("Sure! Here you go.")))])
        await #expect(throws: AIError.self) { try await prose.client.run(AIFixtures.request()) }
    }
}
