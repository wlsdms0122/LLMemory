//
//  NoteEntityTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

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
    
    @Test("the notes of an entity come by when each was last retrieved, and one that never was by when it was made")
    func entityHitsFollowUsage() throws {
        // Given
        home.createNote(id: "meadow", fields: ["entities": ["Atlas"]])
        
        try home.write { database in
            try database.execute(sql: """
                UPDATE note_identities SET created_at = 100;
                UPDATE note_usage SET last_retrieved_at = 300, hit_count = 2 WHERE note_id = 'orchard';
                UPDATE note_identities SET created_at = 200 WHERE id = 'meadow';
                """)
        }
        
        // When
        let (named, looked) = try home.read { database in
            (
                try FetchEntityHitsOperation(entities: ["Atlas"]).execute(database),
                try LookupEntitiesOperation(name: "Atlas", limit: 5).execute(database)
            )
        }
        
        // Then
        for hits in [named, looked] {
            #expect(hits.map { hit in "\(hit.noteId) \(hit.lastSeenAt) \(hit.hitCount)" } == ["orchard 300 2", "meadow 200 0", "harbor 100 0"])
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
