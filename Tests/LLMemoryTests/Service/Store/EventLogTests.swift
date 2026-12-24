//
//  EventLogTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/16/26.
//

import Testing
import Foundation
import SQLiteKit
@testable import LLMemory

@Suite("EventLog Tests")
struct EventLogTests {
    // MARK: - Property
    private let home: MemoryHome

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }

    // MARK: - Test
    @Test("a command this binary does not know is skipped, not replayed as something else")
    func unknownCommandIsSkipped() throws {
        try home.write { database in
            try database.execute(
                sql: "INSERT INTO events (ts, kind, session_id, payload) VALUES (?, ?, NULL, ?)",
                arguments: [1_000, EventKind.retrieval.rawValue,
                    #"{"cmd":"telepathy","query":"quokka"}"#]
            )
        }

        let logged = try home.readScope { db in try RetrievalLog().queries(db, limit: 10) }

        #expect(logged.isEmpty)
    }

    @Test("a logged query is read back with what it takes to ask it again")
    func replayCarriesOnlyItsOwnInputs() throws {
        try home.write { database in
            try RecordEventOperation(
                kind: .retrieval,
                payload: EventPayload(
                    command: .search, ["query": "a", "tags": JSONValue(["swift"]), "limit": 3]).json,
                ts: 1_000
            )
                .execute(database)
            try RecordEventOperation(
                kind: .retrieval,
                payload: EventPayload(command: .related, ["text": "b"]).json,
                ts: 1_001
            )
                .execute(database)
        }

        let logged = try home.readScope { db in try RetrievalLog().queries(db, limit: 10) }
        let replays = logged.map { query in query.replay }

        #expect(Set(logged.map(\.text)) == ["a", "b"])
        #expect(replays.count == 2)
        #expect(replays.contains { replay in
            if case let .search(tags, limit) = replay { return tags == ["swift"] && limit == 3 }

            return false
        })
        #expect(replays.contains { replay in
            if case .related = replay { return true }

            return false
        })
    }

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

    @Test("the command survives an encoding failure — it is what the readers select on")
    func failedEncodeKeepsItsCommand() {
        let lost = EventPayload(command: .search, ["count": .number(.nan)])
        let decoded = try? JSONSerialization.jsonObject(with: Data(lost.json.utf8)) as? [String: Any]

        #expect(decoded?["cmd"] as? String == RetrievalCommand.search.rawValue)
        #expect(decoded?["payload_encode_failed"] as? Bool == true)
    }

    // MARK: - Private
}
