//
//  NoteDeletionTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

/// Deleting a note is guarded by what still points at it. A citation someone wrote is a reason to stop
/// and ask; an edge the system learned by itself is not.
@Suite("NoteDeletion Tests", .serialized)
struct NoteDeletionTests {
    // MARK: - Property
    private let home: MemoryHome
    private let lifecycle: NoteLifecycle
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        lifecycle = NoteLifecycle(home)
    }
    
    // MARK: - Test
    @Test("deleting a note takes its file and its rows with it")
    func deleteRemovesFileAndRows() throws {
        // Given
        lifecycle.create("tdb-del1")
        
        let file = try home.indexedPath(of: "tdb-del1")
        
        #expect(FileManager.default.fileExists(atPath: file.path))
        
        // When
        let result = home.apply(["op": "delete_note", "id": "tdb-del1", "reason": "test cleanup"])
        
        // Then
        let remaining = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT 1 FROM notes WHERE id = 'tdb-del1'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(remaining == nil)
    }
    
    @Test("a note that another cites is not deleted unless the caller insists")
    func citationBlocksDelete() throws {
        // Given
        lifecycle.create("tdb-d1")
        lifecycle.create("tdb-d2")
        
        try home.linkNotes("tdb-d2", "tdb-d1", kind: "reference")
        
        // When
        let result = home.apply(["op": "delete_note", "id": "tdb-d1", "reason": "test"])
        
        // Then
        #expect(result.status != "ok")
        #expect(result.error.contains("tdb-d2"), "\(result.error)")
    }
    
    @Test("every member of a sibling family is guarded, not just the one the sort order reaches first")
    func deleteGuardProtectsEverySibling() throws {
        // Given
        let family = ["aaa-frag", "mmm-frag", "zzz-frag"]
        
        for noteId in family { lifecycle.create(noteId) }
        
        try home.database().write { database in
            try LinkSiblingsOperation(ids: family, now: home.now).execute(database)
        }
        
        // When
        
        // Then
        for noteId in family {
            let result = home.apply(["op": "delete_note", "id": noteId, "reason": "test"])
            
            #expect(result.status != "ok", "sibling \(noteId) was deleted without force")
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
