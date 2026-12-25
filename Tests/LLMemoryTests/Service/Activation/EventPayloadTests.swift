//
//  EventPayloadTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/16/26.
//

import Testing
import Foundation
@testable import LLMemory

@Suite("EventPayload Tests")
struct EventPayloadTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a field with nothing in it is absent from the payload, not present as null")
    func absentFieldsAreNotWritten() {
        let payload = EventPayload(["kept": "yes", "dropped": nil])
        let decoded = try? JSONSerialization.jsonObject(
            with: Data(payload.json.utf8)) as? [String: Any]

        #expect(decoded?.keys.sorted() == ["kept"])
    }

    @Test("a payload that could not be encoded says so instead of arriving empty")
    func failedEncodeIsDistinguishableFromEmpty() {
        let lost = EventPayload(["count": .number(.nan)])

        #expect(lost.json != "{}")
        #expect(lost.json.contains("payload_encode_failed"))
        #expect(EventPayload([:]).json == "{}", "carrying nothing is not the same as losing it")
    }

    // MARK: - Private
}
