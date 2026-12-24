//
//  NoteEntityTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import Testing
import SQLiteKit
@testable import LLMemory

@Suite("Note Entity Tests", .serialized)
struct NoteEntityTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "harbor", fields: ["entities": ["Atlas"]])
        home.createNote(id: "orchard", fields: ["entities": ["Atlas"]])
    }
    
    // MARK: - Test
    @Test("a stale note is not among the notes of an entity")
    func staleNoteIsNoHit() throws {
        // Given
        try home.write { database in try database.execute(sql: "UPDATE notes SET stale = 1 WHERE id = 'orchard'") }
        
        // When
        let hits = try home.read { database in try FetchEntityHitsOperation(entities: ["Atlas"]).execute(database) }
        
        // Then
        #expect(hits.map(\.noteId) == ["harbor"])
    }
    
    @Test("a rebuild keeps how often an entity was hit")
    func rebuildKeepsHitCount() throws {
        // Given
        try home.write { database in
            try database.execute(sql: "UPDATE entity_index SET hit_count = 9 WHERE note_id = 'harbor'")
        }
        
        // When
        _ = try Indexer().buildLocked(home.connection(), home.brain, rebuild: true)
        
        // Then
        let hitCount = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT hit_count FROM entity_index WHERE note_id = 'harbor'")
        }
        
        #expect(hitCount == 9)
    }
    
    // MARK: - Private
}
