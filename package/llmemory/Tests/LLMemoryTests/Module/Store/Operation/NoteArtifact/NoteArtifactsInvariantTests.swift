//
//  NoteArtifactsInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

/// A table that hangs on `notes` holds what a file says, and one that hangs on `note_identities` what no file gives
/// back. The tables are read from the schema, so one that is added is held to the rule of its place.
@Suite("NoteArtifactsInvariant Tests", .serialized)
struct NoteArtifactsInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a rebuild gives back what the files say and keeps what they do not, row by row")
    func rebuildLosesNothing() throws {
        // Given
        try fillEveryTable(of: "full", beside: "other")
        
        let tables = try cascadingTables(of: "notes") + cascadingTables(of: "note_identities")
        let before = try rows(of: tables)
        
        for table in tables {
            #expect(before[table]?.isEmpty == false, "nothing fills '\(table)': add to `fillEveryTable`")
        }
        
        // When
        _ = try indexer.buildLocked(home.connection(), home.brain, rebuild: true)
        
        // Then
        let after = try rows(of: tables)
        
        for table in tables {
            #expect(after[table] == before[table], "the rebuild changed '\(table)'")
        }
    }
    
    @Test("a split says of everything kept with the note where it goes")
    func splitPlacesEveryKeptRow() throws {
        // Given
        try fillEveryTable(of: "full", beside: "other")
        
        // When
        let result = home.apply([
            "op": "split_note", "from_id": "full",
            "into": [
                ["id": "first", "title": "First", "tags": ["flow"], "summary": "s", "sections": ["## One"]],
                ["id": "second", "title": "Second", "tags": ["flow"], "summary": "s", "sections": ["## Two"]]
            ],
            "routing": [
                ["type": "term", "term": "zephyrine quasar", "to": ["first"]],
                ["type": "link", "kind": "assoc", "neighbor": "other", "to": ["second"]]
            ]
        ])
        
        // Then
        #expect(result.status == "ok")
        
        let holders = try cascadingTables(of: "note_identities")
            .reduce(into: [String: Set<String>]()) { holders, table in
                holders[table] = try self.holders(in: table)
            }
        
        #expect(holders == [
            "note_events": ["first", "second"],
            "note_links": ["first", "second"],
            "note_reading_costs": ["first", "second"],
            "note_retrieval_terms": ["first"],
            "note_source": ["first", "second"],
            "note_usage": ["first", "second"],
            "candidate_dismissals": [],
            "ripple_flags": []
        ])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func fillEveryTable(of id: String, beside other: String) throws {
        let source = home.url.appendingPathComponent("source.txt")
        
        try "grounding".write(to: source, atomically: true, encoding: .utf8)
        
        home.createNote(id: other)
        
        #expect(home.apply([
            [
                "op": "create_note", "id": id, "title": "Full", "tags": ["flow"], "summary": "s",
                "content": "## One\nzephyrine quasar, see [[\(other)]]\n## Two\nmore\n",
                "source": [source.path], "entities": ["HarborClient"]
            ],
            ["op": "set_frontmatter", "id": id, "fields": ["governs": ["split_note"], "shelf": "top"]],
            [
                "op": "add_retrieval_terms", "id": id, "kind": "alias", "terms": ["zephyrine quasar"],
                "provenance": "t"
            ],
            ["op": "dismiss_candidate", "id": id, "kind": "split", "reason": "keep"],
            ["op": "flag", "id": id, "kind": "reconsolidate", "reason": "look"]
        ]).status == "ok")
        
        try home.write { db in
            try db.execute(sql: "UPDATE note_retrieval_terms SET status = 'active'")
            try db.execute(
                sql: "UPDATE note_usage SET hit_count = 7, last_retrieved_at = 1 WHERE note_id = ?",
                arguments: [id]
            )
            try ReadingLedger(home.brain).add(StoreTransaction(db), id, words: 5, at: 1)
        }
        try home.linkNotes(id, other, kind: "cooccur")
        try home.linkNotes(id, other, kind: "assoc")
        try home.reindexNote(id: id)
    }
    
    /// The tables whose rows go with those of `anchor`.
    private func cascadingTables(of anchor: String) throws -> [String] {
        try home.read { db in
            try String.fetchAll(
                db,
                sql: """
                    SELECT DISTINCT m.name FROM sqlite_master m, pragma_foreign_key_list(m.name) f
                    WHERE m.type = 'table' AND m.name != 'notes' AND f."table" = ? AND f.on_delete = 'CASCADE'
                    ORDER BY m.name
                    """,
                arguments: [anchor]
            )
        }
    }
    
    /// Every row as text, without the `id` that the database gives and the time a link was written, which is that of the
    /// rebuild for one that a file gives.
    private func rows(of tables: [String]) throws -> [String: [String]] {
        try home.read { db in
            try tables.reduce(into: [:]) { rows, table in
                let columns = try String.fetchAll(
                    db,
                    sql: """
                        SELECT name FROM pragma_table_info(?1)
                        WHERE name != 'id' AND NOT (?1 = 'note_links' AND name = 'created_at') ORDER BY cid
                        """,
                    arguments: [table]
                )
                let text = columns.map { column in "quote(\(column))" }.joined(separator: " || ' ' || ")
                
                rows[table] = try String.fetchAll(db, sql: "SELECT \(text) FROM \(table) ORDER BY 1")
            }
        }
    }
    
    private func holders(in table: String) throws -> Set<String> {
        let columns = table == "note_links" ? ["src", "dst"] : ["note_id"]
        
        return try home.read { db in
            try columns.reduce(into: Set<String>()) { holders, column in
                holders.formUnion(try String.fetchAll(db, sql: "SELECT DISTINCT \(column) FROM \(table)"))
            }
        }
            .subtracting(["other"])
    }
}
