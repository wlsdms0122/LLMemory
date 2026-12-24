//
//  StructuralLossInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLiteKit
import Testing
@testable import LLMemory

@Suite("StructuralLossInvariant Tests", .serialized)
struct StructuralLossInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("deleting an id twice keeps both texts, and the later one is restored")
    func trashKeepsBoth() throws {
        // Given
        for text in ["first", "second"] {
            home.createNote(id: "harbor", content: "\(text)\n")
            #expect(home.apply(["op": "delete_note", "id": "harbor", "reason": "test"]).status == "ok")
        }
        
        #expect(try trashedTexts().count == 2)
        
        // When
        let result = home.apply(["op": "restore", "id": "harbor"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.bodyText(of: "harbor").contains("second"))
        #expect(try trashedTexts().contains { text in text.contains("first") })
    }
    
    @Test("a delete that is not kept leaves the trash as it was, though the id is there already")
    func trashIsRestored() throws {
        // Given
        home.createNote(id: "harbor", content: "first\n")
        #expect(home.apply(["op": "delete_note", "id": "harbor", "reason": "test"]).status == "ok")
        home.createNote(id: "harbor", content: "second\n")
        
        let before = try trashedTexts()
        
        // When
        let result = home.apply([
            ["op": "delete_note", "id": "harbor", "reason": "test"],
            [
                "op": "create_note", "id": "orchard", "title": "title",
                "tags": ["flow"], "summary": "summary", "content": "## A\n## A\n"
            ]
        ])
        
        // Then
        #expect(result.status == "failed", "\(result.error)")
        #expect(try trashedTexts() == before)
        #expect(try home.bodyText(of: "harbor").contains("second"))
    }
    
    @Test("a link without a direction that a split divides is stored with its ends in order")
    func dividedLinksAreInOrder() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "orchard")
        try home.linkNotes("harbor", "orchard", kind: "cooccur")
        
        // When
        let result = home.apply(try home.operations(Self.split))
        
        // Then
        let links = try home.read { database in
            try String.fetchAll(database, sql: "SELECT src || ' ' || dst FROM note_links WHERE kind = 'cooccur' ORDER BY 1")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(links == ["orchard pier", "orchard quay"])
    }
    
    @Test("a note whose file cannot be taken away is not ended", arguments: [merge, split])
    func fileThatStaysKeepsItsNote(operations: String) throws {
        // Given
        let harbor = operations.replacingOccurrences(of: #""harbor""#, with: #""shut.harbor""#)
        
        home.createNote(id: "shut.harbor", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "orchard")
        
        let before = try home.bodyText(of: "orchard")
        let folder = home.layout.cortexRoot.appendingPathComponent("shut").path
        
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        
        // When
        let result = home.apply(try home.operations(harbor))
        
        // Then
        #expect(result.status == "failed")
        #expect(try home.noteExists("shut.harbor"))
        #expect(try home.bodyText(of: "orchard") == before)
        #expect(try !home.noteExists("pier"))
        #expect(try trashedTexts().isEmpty)
    }
    
    @Test("a note that was merged or split can be restored", arguments: [merge, split])
    func endedNoteIsRestored(operations: String) throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "orchard")
        #expect(home.apply(try home.operations(operations)).status == "ok")
        
        // When
        let result = home.apply(["op": "restore", "id": "harbor"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.bodyText(of: "harbor").hasSuffix("## A\nx\n## B\ny\n"))
    }
    
    @Test("a merge adds up the hit counts of an entity both notes have")
    func mergeAddsEntityHitCounts() throws {
        // Given
        for (id, hitCount) in [("harbor", 5), ("orchard", 3)] {
            try home.reindexFile(at: try home.writeNoteFile(id: id, body: "# body", entities: ["lantern"]))
            try home.write { database in
                try database.execute(sql: "UPDATE entity_index SET hit_count = ? WHERE note_id = ?", arguments: [hitCount, id])
            }
        }
        
        // When
        let result = home.apply(try home.operations(Self.merge))
        
        // Then
        let hitCount = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT hit_count FROM entity_index WHERE note_id = 'orchard' AND entity = 'lantern'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(hitCount == 8)
    }
    
    // MARK: - Private
    private static let merge = #"[{"op":"merge_notes","into_id":"orchard","from_ids":["harbor"],"merged_content":"merged","summary":"s","tags":["t"]}]"#
    private static let split = ###"""
        [{"op":"split_note","from_id":"harbor","into":[
            {"id":"pier","title":"t","summary":"s","tags":["t"],"sections":["## A"]},
            {"id":"quay","title":"t","summary":"s","tags":["t"],"sections":["## B"]}
        ]}]
        """###
    
    private func trashedTexts() throws -> [String] {
        let files = FileManager.default.enumerator(at: home.layout.trash, includingPropertiesForKeys: nil)?
            .compactMap { element in element as? URL }
            .filter { file in file.pathExtension == "md" } ?? []
        
        return try files.map { file in try String(contentsOf: file, encoding: .utf8) }.sorted()
    }
}
