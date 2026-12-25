//
//  MigrateNoteTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLiteKit
import Testing
@testable import LLMemory

@Suite("MigrateNote Tests", .serialized)
struct MigrateNoteTests {
    // MARK: - Property
    private let home: MemoryHome
    private let links: LinkGraph
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        links = LinkGraph(home)
    }
    
    // MARK: - Test
    @Test("a note that is given another id is cited by that id")
    func citationsFollowTheId() throws {
        // Given
        try home.reindexFile(at: try home.writeNoteFile(id: "harbor", body: "# body"))
        try home.reindexFile(at: try home.writeNoteFile(id: "map", body: "see [[harbor]] and `harbor` for context"))
        
        #expect(try links.referenceEdges(from: "map", to: "harbor") == 1)
        
        // When
        let result = home.apply(["op": "migrate_note", "id": "harbor", "new_id": "coast.harbor"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try links.referenceEdges(from: "map", to: "coast.harbor") == 1)
        #expect(try links.edges(pointingAt: "harbor") == 0)
        #expect(try links.markers(from: "map", to: "harbor") == 0)
        #expect(try links.unresolvedStaleReferenceFlags(on: "map") == 0)
        #expect(try home.bodyText(of: "map").contains("see [[coast.harbor]] and `coast.harbor` for context"))
    }
    
    @Test("a migrate that is not kept leaves the notes that cite the id, and no file at the new one")
    func citingFilesAreRestored() throws {
        // Given
        try home.reindexFile(at: try home.writeNoteFile(id: "harbor", body: "# body"))
        try home.reindexFile(at: try home.writeNoteFile(id: "map", body: "see [[harbor]] for context"))
        
        let before = try home.bodyText(of: "map")
        
        // When
        let result = home.apply([
            ["op": "migrate_note", "id": "harbor", "new_id": "coast.harbor"],
            ["op": "patch_section", "id": "coast.harbor", "section": "## None", "action": "append", "content": "x"]
        ])
        
        // Then
        #expect(result.status == "rejected", "\(result.error)")
        #expect(try home.bodyText(of: "map") == before)
        #expect(!FileManager.default.fileExists(atPath: home.layout.file(forId: "coast.harbor").path))
    }
    
    @Test("a note is not given an id that the same request just made")
    func idMadeInTheRequestIsTaken() {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply([
            [
                "op": "create_note", "id": "orchard", "title": "title",
                "tags": ["flow"], "summary": "summary", "content": "body\n"
            ],
            ["op": "migrate_note", "id": "harbor", "new_id": "orchard"]
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("collision"), "\(result.error)")
    }
    
    @Test("the hit counts of a note's entities go with it to its new id")
    func entityHitCountsAreKept() throws {
        // Given
        try home.reindexFile(at: try home.writeNoteFile(id: "harbor", body: "# body", entities: ["lantern"]))
        try home.write { database in try database.execute(sql: "UPDATE entity_index SET hit_count = 5") }
        
        // When
        let result = home.apply(["op": "migrate_note", "id": "harbor", "new_id": "orchard"])
        
        // Then
        let hitCount = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT hit_count FROM entity_index WHERE note_id = 'orchard' AND entity = 'lantern'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(hitCount == 5)
    }
    
    // MARK: - Private
}
