//
//  PolicyTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Policy Tests")
struct PolicyTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("surface and notSurface partition the corpus — every note is on exactly one side")
    func surfaceAndNotSurfacePartitionAllNotes() throws {
        // Given — an in-memory table is enough: the subject is the SQL the atoms emit, not the brain.
        let queue = try Connection()
        
        try queue.write { database in
            try database.execute(sql: """
                CREATE TABLE notes (
                  id TEXT PRIMARY KEY, stale INTEGER,
                  template TEXT, locked INTEGER, priority TEXT
                )
                """)
            
            for (index, stale) in [0, 1].enumerated() {
                try database.execute(
                    sql: "INSERT INTO notes VALUES (?, ?, NULL, 0, 'lazy')",
                    arguments: ["n\(index + 1)", stale]
                )
            }
        }
        
        // When
        try queue.read { database in
            let total = try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM notes")!
            let surfaced = try Int.fetchOne(
                database,
                sql: "SELECT COUNT(*) FROM notes WHERE \(Policy.surface(""))"
            )!
            let withheld = try Int.fetchOne(
                database,
                sql: "SELECT COUNT(*) FROM notes WHERE \(Policy.notSurface(""))"
            )!
            let both = try Int.fetchOne(
                database,
                sql: """
                    SELECT COUNT(*) FROM notes \
                    WHERE (\(Policy.surface(""))) AND (\(Policy.notSurface("")))
                    """
            )!
            
            // Then
            #expect(surfaced + withheld == total, "surface + notSurface must cover every note")
            #expect(both == 0, "surface and notSurface must be disjoint")
            #expect(surfaced == 1, "only the stale=0 note is on the surface")
        }
    }
    
    @Test("a note that is stale, eager, locked or made from a template is not proposed for a split", arguments: [
        "stale = 1", "priority = 'eager'", "locked = 1", "template = 'frame'"
    ])
    func guardedNoteIsNoSplitCandidate(guarded: String) async throws {
        // Given
        let home = try await MemoryHome()
        
        let content = (1...4)
            .map { index in "## Part \(index)\n" + String(repeating: "word ", count: 150) + "\n" }
            .joined()
        
        for id in ["harbor", "orchard"] { home.createNote(id: id, tags: ["one", "two", "three"], content: content) }
        
        // When
        try home.write { database in try database.execute(sql: "UPDATE notes SET \(guarded) WHERE id = 'harbor'") }
        
        // Then
        let candidates = try home.readScope { db in try home.candidateDetector.splitCandidates(db).map(\.id) }
        
        #expect(candidates == ["orchard"], "\(candidates)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
