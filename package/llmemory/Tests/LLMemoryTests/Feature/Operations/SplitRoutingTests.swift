//
//  SplitRoutingTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("SplitRouting Tests", .serialized)
struct SplitRoutingTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a split that takes a section and one inside it is rejected")
    func overlappingSectionsRejectedBeforeFileWork() throws {
        // Given
        home.createNote(id: "src", content: "## A\nalpha\n### B\nbeta\n## C\ngamma\n")
        
        // When
        let result = home.apply(["op": "split_note", "from_id": "src", "into": [
            [
                "id": "rt-a", "title": "A", "tags": ["flow"], "summary": "summary",
                "sections": ["## A", "## A > ### B"]
            ],
            [
                "id": "rt-b", "title": "C", "tags": ["flow"], "summary": "summary",
                "sections": ["## C"]
            ]
        ]])
        
        // Then
        #expect(result.status == "rejected", "overlapping sections must be rejected, got \(result.status)")
        #expect(try childCount() == 0, "a rejected split must not create any child")
        #expect(try home.noteExists("src"))
    }
    
    @Test("a split that says nothing of a proposal names it as a conflict")
    func unroutedAssociationReturnsConflict() throws {
        // Given
        try seedSourceAndNeighbor()
        try seedAssociationEdge()
        
        // When
        let result = home.apply(["op": "split_note", "from_id": "src", "into": children])
        
        // Then
        #expect(result.status == "conflict")
        #expect(result.conflict?.unresolved.contains { item in
            item.type == "link" && item.kind == "assoc" && item.neighbor == "nbr"
        } == true)
        #expect(try childCount() == 0, "a conflict must not partially apply the split")
        #expect(try home.noteExists("src"))
    }
    
    @Test("a split told to keep the note names a proposal too when no text is left")
    func keepWithEmptyRemainderStillConflictsOnUncovered() throws {
        // Given
        try seedSourceAndNeighbor()
        try seedAssociationEdge()
        
        // When
        let result = home.apply([
            "op": "split_note", "from_id": "src", "into": children, "remainder": ["keep": true]
        ])
        
        // Then
        #expect(result.status == "conflict",
            "keep:true with an empty remainder must still conflict on an uncovered artifact")
        #expect(result.conflict?.unresolved.contains { item in
            item.type == "link" && item.neighbor == "nbr"
        } == true)
        #expect(try associationEdges(touching: "src") == 1, "a conflict must roll back, leaving the source's edge intact")
    }
    
    // MARK: - Public
    // MARK: - Private
    private var children: [[String: Any]] {
        [
            [
                "id": "rt-a", "title": "A", "tags": ["flow"],
                "summary": "summary", "sections": ["## A"]
            ],
            [
                "id": "rt-b", "title": "B", "tags": ["flow"],
                "summary": "summary", "sections": ["## B"]
            ]
        ]
    }
    
    private func seedSourceAndNeighbor() throws {
        home.createNote(id: "src", content: "## A\nalpha\n## B\nbeta\n")
        home.createNote(id: "nbr", content: "## X\nneighbor\n")
    }
    
    private func seedAssociationEdge() throws {
        try home.linkNotes("nbr", "src", kind: "assoc")
    }
    
    private func childCount() throws -> Int {
        try home.read { database in
            try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM notes WHERE id IN ('rt-a','rt-b')") ?? 0
        }
    }
    
    private func associationEdges(touching noteId: String) throws -> Int {
        try home.read { database in
            try Int.fetchOne(database, sql: """
                SELECT COUNT(*) FROM note_links WHERE kind='assoc' AND (src = ? OR dst = ?)
                """, arguments: [noteId, noteId]) ?? 0
        }
    }
}
