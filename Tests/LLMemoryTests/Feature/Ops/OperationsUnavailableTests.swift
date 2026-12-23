//
//  OperationsUnavailableTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/10/26.
//

import Foundation
import Testing
@testable import LLMemory

// The "failure is a status" contract on the production gate itself: a store
// over a brain that is not there must normalize to `unavailable`. Nothing ran
// and nothing was interpreted. A write fails at the fence and a read at the
// connection, and both have to come back as the same status.
//
// No home fixture is involved, so awaiting here holds no fixture lock.
@Suite("OperationsUnavailable Tests")
struct OperationsUnavailableTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a connect failure is normalized to the unavailable status, not an exception")
    func connectFailureNormalizesToUnavailable() async throws {
        // Given
        let home = "/nonexistent-\(UUID().uuidString)"
        let storage = SQLiteStorage(
            databaseURL: URL(fileURLWithPath: "\(home)/data/memory.db"),
            migrations: []
        )
        let store = try await BrainStore.open(
            storage,
            dataDirectory: URL(fileURLWithPath: "\(home)/data")
        )
        let operations = Container(storage: store, brain: BrainContext(home: home)).operations

        // When
        let applied = await operations.apply(
            payloadJSON: #"{"ops":[{"op":"flag","id":"x","kind":"reconsolidate","reason":"r"}],"rationale":"r"}"#,
            sessionId: nil
        )
        let dryRun = await operations.dryRun(
            payloadJSON: #"{"ops":[{"op":"flag","id":"x","kind":"reconsolidate","reason":"r"}],"rationale":"r"}"#,
            sessionId: nil
        )

        // Then
        #expect(applied.status == "unavailable", "\(applied.status): \(applied.error)")
        #expect(dryRun.status == "unavailable", "\(dryRun.status): \(dryRun.error ?? "")")
    }

    // MARK: - Private
}
