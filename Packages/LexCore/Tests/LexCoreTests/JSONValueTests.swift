import Foundation
import Testing
@testable import LexCore

@Suite struct JSONValueTests {
    private func decode(_ s: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(s.utf8))
    }

    @Test func decodesEveryKind() throws {
        let v = try decode(#"{"s":"x","n":2.5,"i":3,"t":true,"f":false,"z":null,"a":[1,"b",[]],"o":{"k":{}}}"#)
        guard case let .object(o) = v else { Issue.record("not an object"); return }
        #expect(o["s"] == .string("x"))
        #expect(o["n"] == .number(2.5))
        #expect(o["i"] == .number(3))
        #expect(o["t"] == .bool(true))
        #expect(o["f"] == .bool(false))
        #expect(o["z"] == .null)
        #expect(o["a"] == .array([.number(1), .string("b"), .array([])]))
        #expect(o["o"] == .object(["k": .object([:])]))
    }

    @Test func roundTripsThroughPlainCoders() throws {
        let v: JSONValue = .object([
            "points": .array([.object(["index": .number(0), "hit": .bool(true), "evidence": .string("quoted")])]),
            "additionalProperties": .bool(false),
            "feedback": .null,
        ])
        let data = try JSONEncoder().encode(v)
        #expect(try JSONDecoder().decode(JSONValue.self, from: data) == v)
    }

    @Test func jsonCodingLeavesObjectKeysAlone() throws {
        let v: JSONValue = .object(["additionalProperties": .bool(false), "law_tags": .array([]), "C-3F2A": .null])
        let data = try JSONCoding.encoder.encode(v)
        #expect(String(decoding: data, as: UTF8.self).contains("additionalProperties"))
        #expect(try JSONCoding.decoder.decode(JSONValue.self, from: data) == v)
    }

    @Test func topLevelScalars() throws {
        #expect(try decode("true") == .bool(true))
        #expect(try decode("0") == .number(0))
        #expect(try decode(#""0""#) == .string("0"))
        #expect(try decode("null") == .null)
    }
}
