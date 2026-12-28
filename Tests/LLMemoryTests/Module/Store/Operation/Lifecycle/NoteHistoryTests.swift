//
//  NoteHistoryTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Note History Tests", .serialized)
struct NoteHistoryTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "harbor")
    }
    
    // MARK: - Test
    @Test("a note's history comes back newest first, as far as asked")
    func newestFirst() throws {
        // Given
        home.apply(["op": "flag", "id": "harbor", "kind": "reconsolidate", "reason": "why"])
        
        // When
        
        // Then
        #expect(try kinds() == ["flagged", "created"])
        #expect(try kinds(limit: 1) == ["flagged"])
    }
    
    @Test("a note that is valid again is no longer stale, and its history says both")
    func revalidating() throws {
        // Given
        home.apply(["op": "invalidate", "id": "harbor", "reason": "old"])
        
        // When
        let result = home.apply(["op": "revalidate", "id": "harbor", "reason": "checked"])
        
        // Then
        let stale = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT stale FROM notes WHERE id = 'harbor'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(stale == 0)
        #expect(try kinds() == ["revalidated", "invalidated", "created"])
    }
    
    @Test("a note that is not stale cannot be made valid again")
    func revalidatingAFreshNote() {
        // Given
        
        // When
        let result = home.apply(["op": "revalidate", "id": "harbor", "reason": "checked"])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("not stale"))
    }
    
    @Test("an edit of a section is kept with the operation that made it")
    func editingASection() throws {
        // Given
        
        // When
        home.apply(["op": "patch_section", "id": "harbor", "section": "## A", "action": "replace", "content": "new\n"])
        
        // Then
        let latest = try #require(try history(limit: 1).first)
        
        #expect(latest.kind == "edited")
        #expect(latest.reason?.contains("patch_section") == true)
    }
    
    @Test("an edit of the front matter is an edit")
    func editingTheFrontmatter() throws {
        // Given
        
        // When
        home.apply(["op": "set_frontmatter", "id": "harbor", "fields": ["summary": "other"]])
        
        // Then
        #expect(try kinds() == ["edited", "created"])
    }
    
    @Test("what happened longer ago than the retention is forgotten, and the rest is not")
    func pruning() throws {
        // Given
        try home.write { database in
            try database.execute(
                sql: "UPDATE note_events SET at = ?",
                arguments: [home.now - 181 * 86_400]
            )
        }
        home.apply(["op": "flag", "id": "harbor", "kind": "reconsolidate", "reason": "why"])
        
        // When
        let pruned = try home.write { database in
            try PruneNoteEventsOperation(now: home.now, retentionDays: 180).execute(database)
        }
        
        // Then
        #expect(pruned == 1)
        #expect(try kinds() == ["flagged"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func history(limit: Int = 50) throws -> [NoteHistoryEvent] {
        try home.read { database in try FetchNoteHistoryOperation(noteId: "harbor", limit: limit).execute(database) }
    }
    
    private func kinds(limit: Int = 50) throws -> [String] {
        try history(limit: limit).map(\.kind)
    }
}
