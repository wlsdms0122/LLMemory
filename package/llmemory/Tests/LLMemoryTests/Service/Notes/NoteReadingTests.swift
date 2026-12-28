//
//  NoteReadingTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Note Reading Tests", .serialized)
struct NoteReadingTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "harbor", summary: "where boats rest")
        home.createNote(id: "orchard")
    }
    
    // MARK: - Test
    @Test("an opened note comes with how often it was retrieved and when it was made")
    func openedNoteHasItsUse() throws {
        // Given
        try home.write { database in
            try database.execute(sql: """
                UPDATE note_usage SET hit_count = 7 WHERE note_id = 'harbor';
                UPDATE note_identities SET created_at = 5 WHERE id = 'harbor';
                """)
        }
        
        // When
        let found = try home.readScope { db in try home.notesService.get(db, ids: ["harbor"], sessionId: nil).found }
        
        // Then
        #expect(found.map(\.hitCount) == [7])
        #expect(found.map(\.createdAt) == [5])
    }
    
    @Test("a listed note comes with its summary")
    func listedNoteHasItsSummary() throws {
        // Given
        
        // When
        let rows = try list(.init())
        
        // Then
        #expect(rows.first { row in row.id == "harbor" }?.summary == "where boats rest")
    }
    
    @Test("asking for notes whose sources changed gives those alone")
    func listsBySourceStaleness() throws {
        // Given
        try home.write { database in
            try database.execute(sql: """
                INSERT OR REPLACE INTO note_source (note_id, source_stale) VALUES ('harbor', 1), ('orchard', 0)
                """)
        }
        
        // When
        let rows = try list(.init(sourceStale: true))
        
        // Then
        #expect(rows.map(\.id) == ["harbor"])
        #expect(rows.map(\.sourceStale) == [true])
    }
    
    @Test("a list is no longer than its limit")
    func listIsLimited() throws {
        // Given
        
        // When
        let rows = try list(.init(limit: 1))
        
        // Then
        #expect(rows.map(\.id) == ["harbor"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func list(_ filter: NoteListFilter) throws -> [NoteListRow] {
        try home.readScope { db in try home.notesService.list(db, filter) }
    }
}
