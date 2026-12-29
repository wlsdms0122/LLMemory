//
//  SectionCollisionTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("SectionCollision Tests", .serialized)
struct SectionCollisionTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note with two sections on one path is not made, and the path is named")
    func createIsRefused() {
        // Given
        
        // When
        let result = home.createNote(id: "harbor", content: "## A\n### X\nfoo\n### X\nbar\n")
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("section invariant violated"))
        #expect(result.error.contains("## A > ### X"), "\(result.error)")
        #expect(!FileManager.default.fileExists(atPath: home.layout.file(forId: "harbor").path))
    }
    
    @Test("a patch that would put two sections on one path is refused")
    func patchIsRefused() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\n### X\nbody\n")
        
        let before = try home.bodyText(of: "harbor")
        
        // When
        let result = home.apply([
            "op": "patch_section", "id": "harbor", "section": "## A",
            "action": "append", "content": "\n### X\nagain\n"
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("section invariant violated"))
        #expect(try home.bodyText(of: "harbor") == before)
    }
    
    @Test("a patch that would put two sections on one path is refused in a note whose file is a link")
    func patchOfALinkedNoteIsRefused() throws {
        // Given
        home.createNote(id: "harbor.pier", content: "## A\n### X\nbody\n")
        
        let file = home.layout.file(forId: "harbor.pier")
        
        try FileManager.default.moveItem(at: file, to: home.url.appendingPathComponent("outside.md"))
        try FileManager.default.createSymbolicLink(atPath: file.path, withDestinationPath: "../../outside.md")
        
        // When
        let result = home.apply([
            "op": "patch_section", "id": "harbor.pier", "section": "## A",
            "action": "append", "content": "\n### X\nagain\n"
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("section invariant violated"), "\(result.error)")
    }
    
    @Test("a rename that would put two sections on one path is refused")
    func renameIsRefused() {
        // Given
        home.createNote(id: "harbor.pier", content: "## A\nx\n## B\ny\n")
        
        // When
        let result = home.apply(["op": "rename_section", "id": "harbor.pier", "section": "## B", "new_title": "A"])
        
        // Then
        #expect(result.status == "rejected")
    }
    
    @Test("a collision made while a note is given another id is refused")
    func renameInAMovedNoteIsRefused() {
        // Given
        home.createNote(id: "harbor.pier", content: "## A\nx\n## B\ny\n")
        
        // When
        let result = home.apply([
            ["op": "migrate_note", "id": "harbor.pier", "new_id": "coast.jetty"],
            ["op": "rename_section", "id": "coast.jetty", "section": "## B", "new_title": "A"]
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("coast.jetty: section path collision: ## A"), "\(result.error)")
    }
    
    @Test("a note that already has two sections on one path can still be edited elsewhere, moved and deleted", arguments: [
        ###"[{"op":"patch_section","id":"harbor.pier","section":"## B","action":"append","content":"more"}]"###,
        ###"[{"op":"migrate_note","id":"harbor.pier","new_id":"coast.jetty"}]"###,
        ###"[{"op":"delete_note","id":"harbor.pier","reason":"r"}]"###
    ])
    func keptCollisionStopsNothing(operations: String) throws {
        // Given
        try seedCollidingNote()
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
    }
    
    @Test("a deleted note that has two sections on one path can be restored")
    func keptCollisionIsRestored() throws {
        // Given
        try seedCollidingNote()
        
        #expect(home.apply(["op": "delete_note", "id": "harbor.pier", "reason": "test"]).status == "ok")
        
        // When
        let result = home.apply(["op": "restore", "id": "harbor.pier"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.noteExists("harbor.pier"))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func seedCollidingNote() throws {
        home.createNote(id: "harbor.pier")
        
        try home.overwriteBody(of: "harbor.pier", with: "## A\nx\n## A\ny\n## B\nz\n")
        try home.reindexNote(id: "harbor.pier")
    }
}
