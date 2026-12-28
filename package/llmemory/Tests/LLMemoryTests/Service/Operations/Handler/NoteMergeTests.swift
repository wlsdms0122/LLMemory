//
//  NoteMergeTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Note Merge Tests", .serialized)
struct NoteMergeTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "from")
        home.createNote(id: "into")
    }
    
    // MARK: - Test
    @Test("the use of both notes adds up")
    func usageAddsUp() throws {
        // Given
        try home.write { database in
            try database.execute(sql: "UPDATE note_usage SET hit_count = 4, last_retrieved_at = 200 WHERE note_id = 'from'")
            try database.execute(sql: "UPDATE note_usage SET hit_count = 3, last_retrieved_at = 100 WHERE note_id = 'into'")
        }
        
        // When
        let result = merge()
        
        // Then
        let row = try #require(try home.read { database in
            try Row.fetchOne(database, sql: "SELECT hit_count, last_retrieved_at FROM note_usage WHERE note_id = 'into'")
        })
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(row["hit_count"] as Int == 7)
        #expect(row["last_retrieved_at"] as Int == 200)
    }
    
    @Test("of a term both notes have, the one further along stands with all that was said of it", arguments: [
        (from: "active", into: "rejected", winner: "from"),
        (from: "pending", into: "rejected", winner: "from"),
        (from: "pending", into: "active", winner: "into"),
        (from: "rejected", into: "active", winner: "into")
    ])
    func strongerTermStands(from: String, into: String, winner: String) throws {
        // Given
        try home.write { database in
            for (noteId, status, time) in [("from", from, 200), ("into", into, 100)] {
                try database.execute(
                    sql: """
                        INSERT INTO note_retrieval_terms (note_id, kind, term, status, provenance, reject_reason, created_at)
                        VALUES (?, 'alias', 'lantern', ?, ?, ?, ?)
                        """,
                    arguments: [noteId, status, noteId, status == "rejected" ? "idf_common" : nil, time]
                )
            }
        }
        
        // When
        let result = merge()
        
        // Then
        let rows = try home.read { database in
            try Row.fetchAll(database, sql: "SELECT * FROM note_retrieval_terms")
        }
        let row = try #require(rows.first)
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(rows.count == 1)
        #expect(row["note_id"] as String == "into")
        #expect(row["status"] as String == (winner == "from" ? from : into))
        #expect(row["provenance"] as String? == winner)
        #expect(row["reject_reason"] as String? == nil)
        #expect(row["created_at"] as Int == (winner == "from" ? 200 : 100))
    }
    
    @Test("a flag both notes have stands with the reason of the one that stays, since the earlier of the two", arguments: ["from", "into"])
    func sharedFlagStands(earlier: String) throws {
        // Given
        try home.write { database in
            for noteId in ["from", "into"] {
                try database.execute(
                    sql: "INSERT INTO ripple_flags (note_id, flag, reason, created_at) VALUES (?, 'stale_ref', ?, ?)",
                    arguments: [noteId, noteId, noteId == earlier ? 10 : 20]
                )
            }
        }
        
        // When
        let result = merge()
        
        // Then
        let row = try #require(try home.read { database in
            try Row.fetchOne(database, sql: "SELECT * FROM ripple_flags WHERE note_id = 'into'")
        })
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(row["reason"] as String? == "into")
        #expect(row["created_at"] as Int == 10)
    }
    
    @Test("dismissals add up, and the later one says what the note was like", arguments: ["from", "into"])
    func laterDismissalStands(later: String) throws {
        // Given
        try home.write { database in
            for noteId in ["from", "into"] {
                let isLater = noteId == later
                
                try database.execute(
                    sql: """
                        INSERT INTO candidate_dismissals
                          (note_id, kind, finding, dismiss_count, word_count, section_count, generation, reason, last_dismissed_at)
                        VALUES (?, 'split', '', ?, ?, ?, ?, ?, ?)
                        """,
                    arguments: isLater ? [noteId, 2, 50, 4, 5, noteId, 200] : [noteId, 1, 10, 1, 3, noteId, 100]
                )
            }
        }
        
        // When
        let result = merge()
        
        // Then
        let row = try #require(try home.read { database in
            try Row.fetchOne(database, sql: "SELECT * FROM candidate_dismissals WHERE note_id = 'into'")
        })
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(row["dismiss_count"] as Int == 3)
        #expect(row["word_count"] as Int == 50)
        #expect(row["section_count"] as Int == 4)
        #expect(row["generation"] as Int == 5)
        #expect(row["reason"] as String? == later)
        #expect(row["last_dismissed_at"] as Int == 200)
    }
    
    @Test("a link without a direction is stored in the order of its ids after a merge")
    func undirectedLinkStaysOrdered() throws {
        // Given
        home.createNote(id: "harbor")
        try home.linkNotes("from", "harbor", kind: "cooccur")
        
        // When
        let result = merge()
        
        // Then
        let links = try home.read { database in
            try String.fetchAll(database, sql: "SELECT src || ' ' || dst FROM note_links WHERE kind = 'cooccur'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(links == ["harbor into"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func merge() -> OperationsResult {
        home.apply([
            "op": "merge_notes", "into_id": "into", "from_ids": ["from"],
            "merged_content": "## A\nmerged\n", "summary": "summary", "tags": ["flow"]
        ])
    }
}
