//
//  MigrationGateInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("MigrationGateInvariant Tests", .serialized)
struct MigrationGateInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a schema that differs from the migrated one is refused, and the refusal names the difference")
    func migrationRefusesDivergedSchema() throws {
        // Given
        try home.write { database in
            try database.execute(sql: "ALTER TABLE note_source DROP COLUMN decl_hash")
        }
        
        home.storage.disconnect()
        
        // When
        
        // Then
        #expect { try home.storage.migrateSchema() } throws: { error in
            guard case let DBError.schemaMismatch(differences) = error else { return false }
            
            return differences.contains(.columnMissing(table: "note_source", column: "decl_hash"))
        }
    }
    
    @Test("a database that has migrations left to take is refused")
    func connectRefusesPendingMigrations() throws {
        // Given
        try setVersion(0)
        
        // When
        
        // Then
        #expect { try home.storage.connect() } throws: { error in
            if case DBError.migrationPending = error { true } else { false }
        }
    }
    
    @Test("a database that took migrations this build does not know is refused")
    func connectRefusesSupersededDatabase() throws {
        // Given
        try setVersion(999)
        
        // When
        
        // Then
        #expect { try home.storage.connect() } throws: { error in
            if case DBError.migrationSuperseded = error { true } else { false }
        }
    }
    
    @Test("a database that took migrations this build does not know is not carried forward by it")
    func migrationRefusesSupersededDatabase() throws {
        // Given
        try setVersion(999)
        
        // When
        
        // Then
        #expect { try home.storage.migrateSchema() } throws: { error in
            if case DBError.migrationSuperseded = error { true } else { false }
        }
    }
    
    @Test("a database that was migrated while a connection to it was open is refused from then on", arguments: [true, false])
    func openConnectionRefusesSupersededDatabase(readOnly: Bool) async throws {
        // Given
        try await home.store.run(Perform(readOnly: readOnly) { _ in })
        try home.write { database in try database.execute(sql: "PRAGMA user_version = 999") }
        
        // When
        
        // Then
        await #expect {
            try await home.store.run(Perform(readOnly: readOnly) { _ in })
        } throws: { error in
            if case BrainStoreError.superseded = error { true } else { false }
        }
    }
    
    @Test("a database that is not there is refused and not made")
    func connectRefusesMissingDatabase() {
        // Given
        let file = home.url.appendingPathComponent("data/other.db")
        
        // When
        
        // Then
        #expect { try SQLiteStorage(databaseURL: file).connect() } throws: { error in
            if case DBError.databaseMissing = error { true } else { false }
        }
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func setVersion(_ version: Int) throws {
        try home.write { database in try database.execute(sql: "PRAGMA user_version = \(version)") }
        
        home.storage.disconnect()
    }
}
