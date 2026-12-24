//
//  SectionInvariantExitInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation
import SQLite
@testable import LLMemory

// The section-path invariant guards what a note becomes. A note that already carries a duplicate
// heading must still be able to leave — otherwise the guard traps the very notes it should let go.
@Suite("SectionInvariantExitInvariant Tests", .serialized)
struct SectionInvariantExitInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note that already has a duplicate heading can still be deleted")
    func aNoteWithADuplicateHeadingCanStillBeDeleted() throws {
        // Given
        try seedCollidingNote(id: "harbor.pier")
        
        // When
        let result = home.apply(["op": "delete_note", "id": "harbor.pier", "reason": "test"])
        
        // Then
        #expect(result.status == "ok",
            "the note's own pre-existing collision blocked its own removal: \(result.error)")
    }
    
    @Test("a deleted note that has a duplicate heading can be restored — soft delete is not one-way")
    func aNoteWithADuplicateHeadingCanBeRestoredAfterDeletion() throws {
        // Given
        try seedCollidingNote(id: "harbor.pier")
        
        #expect(home.apply(["op": "delete_note", "id": "harbor.pier", "reason": "test"]).status == "ok")
        
        // When
        let result = home.apply(["op": "restore", "id": "harbor.pier"])
        
        // Then
        #expect(result.status == "ok", "soft delete turned out to be one-way: \(result.error)")
        #expect(try home.read { database in try NoteExistsOperation(nid: "harbor.pier").execute(database) })
    }
    
    @Test("a note that already has a duplicate heading can still be re-addressed")
    func aNoteWithADuplicateHeadingCanBeMigrated() throws {
        // Given
        try seedCollidingNote(id: "harbor.pier")
        
        // When
        let result = home.apply([
            "op": "migrate_note", "id": "harbor.pier", "new_id": "coast.jetty"
        ])
        
        // Then
        #expect(result.status == "ok", "the note's own collision blocked its migration: \(result.error)")
    }
    
    @Test("introducing a collision into a live note is still refused")
    func aCollisionIntroducedIntoALiveNoteStillRollsBack() {
        // Given
        home.createNote(id: "harbor.pier", content: "## A\nx\n## B\ny\n")
        
        // When
        let result = home.apply([
            "op": "rename_section", "id": "harbor.pier", "section": "## B", "new_title": "A"
        ])
        
        // Then
        #expect(result.status != "ok", "a newly introduced section path collision was committed")
    }
    
    @Test("a collision introduced while a note is re-addressed is refused too")
    func aCollisionIntroducedIntoAMovedNoteStillRollsBack() {
        // Given
        home.createNote(id: "harbor.pier", content: "## A\nx\n## B\ny\n")
        
        // When
        let result = home.apply([
            ["op": "migrate_note", "id": "harbor.pier", "new_id": "coast.jetty"],
            ["op": "rename_section", "id": "coast.jetty", "section": "## B", "new_title": "A"]
        ])
        
        // Then
        #expect(result.status == "failed")
        #expect(result.error.contains("coast.jetty: section path collision: ## A"), "\(result.error)")
    }
    
    // MARK: - Private
    private func seedCollidingNote(id: String) throws {
        home.createNote(id: id, content: "## A\nx\n")
        
        try home.overwriteBody(of: id, with: "## A\nx\n## A\ny\n")
        try home.reindexNote(id: id)
    }
}
