//
//  OperationsUnavailableTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/10/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("OperationsUnavailable Tests")
struct OperationsUnavailableTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a brain that is not there is answered with the unavailable status")
    func connectFailureNormalizesToUnavailable() async throws {
        // Given
        let home = "/nonexistent-\(UUID().uuidString)"
        let brain = BrainContext(home: home)
        let store = try await BrainStore.open(
            SQLiteStorage(databaseURL: brain.layout.db),
            layout: brain.layout
        )
        let operations = Container(storage: store, brain: brain, recordsUse: true).operations
        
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
    
    // MARK: - Public
    // MARK: - Private
}
