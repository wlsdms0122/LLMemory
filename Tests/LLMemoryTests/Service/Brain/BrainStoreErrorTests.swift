//
//  BrainStoreErrorTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

@testable import LLMemory
import SQLiteKit
import Testing

@Suite("BrainStoreError Tests")
struct BrainStoreErrorTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("what the database reports is answered with the command that fixes it", arguments: [
        (DBError.databaseMissing(path: "/brain/data/memory.db"), "llmemory init"),
        (DBError.migrationPending, "llmemory update"),
        (DBError.migrationSuperseded, "Upgrade the binary"),
        (DBError.schemaMismatch([.tableUnexpected("note_meta")]), "tool/migrate-legacy.sh"),
        (DBError.schemaMismatch([.columnUnexpected(table: "notes", column: "indexed_at")]), "tool/migrate-legacy.sh"),
        (DBError.schemaMismatch([.columnMissing(table: "notes", column: "title")]), "schema-mismatch runbook")
    ])
    func descriptionNamesTheRemedy(error: DBError, remedy: String) {
        // Given
        let sut = BrainStoreError(error, brainRoot: "/brain")
        
        // When
        
        // Then
        #expect(sut.description.contains("/brain"))
        #expect(sut.description.contains(remedy))
    }
    
    // MARK: - Public
    // MARK: - Private
}
