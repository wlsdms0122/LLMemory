//
//  NoteFTSEntriesTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Testing
import SQLiteKit
@testable import LLMemory

@Suite("Note FTS Entries Tests", .serialized)
struct NoteFTSEntriesTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note indexed again has the rows it has now and no other, whatever its title", arguments: [
        "Old lamp", "the \"old\" lamp*", "lamp OR harbor", "!?", "Old", "old \"\u{301}lamp", "old\u{0}lamp"
    ])
    func indexingAgainReplacesEveryRow(title: String) throws {
        // Given
        home.createNote(id: "harbor", title: "Old lamp", content: "## A\nlamp\n\n## B\nlamp\n")
        home.createNote(id: "lamp", title: title, content: "## A\none\n\n## B\ntwo\n\n## C\nthree\n")
        home.createNote(id: "orchard", title: "Old lamp", content: "## A\nlamp\n")
        
        // When
        try home.overwriteBody(of: "lamp", with: "## B\nfour\n")
        try home.reindexNote(id: "lamp")
        
        // Then
        #expect(try sections(of: "lamp") == ["", "## B"])
        #expect(try sections(of: "harbor") == ["", "## A", "## B"])
        #expect(try sections(of: "orchard") == ["", "## A"])
    }
    
    @Test("a note whose title changed leaves no row under the old one")
    func changedTitleLeavesNoRow() throws {
        // Given
        home.createNote(id: "lamp", title: "zephyr", content: "## A\none\n")
        
        // When
        let result = home.apply(["op": "set_frontmatter", "id": "lamp", "fields": ["title": "quasar"]])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try sections(of: "lamp") == ["", "## A"])
        #expect(try home.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM notes_fts WHERE notes_fts MATCH 'zephyr'") } == 0)
    }
    
    @Test("rows without a head are found too")
    func rowsWithoutAHeadAreFound() throws {
        // Given
        home.createNote(id: "lamp", content: "## A\none\n\n## B\ntwo\n")
        try home.write { db in try db.execute(sql: "DELETE FROM notes_fts WHERE section = ''") }
        
        // When
        try home.reindexNote(id: "lamp")
        
        // Then
        #expect(try sections(of: "lamp") == ["", "## A", "## B"])
    }
    
    @Test("the sweep takes the rows of an id that has no note and no other")
    func sweepTakesOrphans() throws {
        // Given
        home.createNote(id: "lamp", content: "## A\none\n")
        home.createNote(id: "harbor", content: "## A\none\n")
        
        // When
        let output = try home.write { db in
            try db.execute(sql: "DELETE FROM notes WHERE id = 'lamp'")
            
            return try CorpusReconciler().reconcileSearchIndex(StoreTransaction(db), home.brain)
        }
        
        // Then
        #expect(output.orphansPruned == 1)
        #expect(try sections(of: "lamp").isEmpty)
        #expect(try sections(of: "harbor") == ["", "## A"])
    }
    
    // MARK: - Private
    private func sections(of id: String) throws -> [String] {
        try home.read { db in
            try String.fetchAll(db, sql: "SELECT section FROM notes_fts WHERE id = ? ORDER BY rowid", arguments: [id])
        }
    }
}
