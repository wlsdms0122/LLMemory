//
//  AwayNoteTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

/// What LLMEMORY-1 says of a note whose file is away and no case can hold.
@Suite("Away Note Tests")
struct AwayNoteTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "harbor", content: "## A\nboats\n")
        home.createNote(id: "other", content: "## A\nsee [[harbor]]\n")
        
        #expect(home.apply(["op": "add_retrieval_terms", "id": "harbor", "kind": "cue", "terms": ["zephyrine quasar"]]).status == "ok")
        #expect(home.apply(["op": "set_frontmatter", "id": "harbor", "fields": ["entities": ["Lantern"]]]).status == "ok")
        #expect(home.apply(["op": "flag", "id": "harbor", "kind": "reconsolidate", "reason": "test"]).status == "ok")
        
        try home.linkNotes("harbor", "other", kind: "cooccur")
    }
    
    // MARK: - Test
    @Test("nothing kept of a note that is away is shown", arguments: [false, true])
    func showsNothingOfAnAwayNote(rebuild: Bool) throws {
        // Given
        
        // When
        try takeAway("harbor")
        try index(rebuild: rebuild)
        
        // Then
        let shown: [String: Bool] = try home.read { db in
            [
                "links": try !FetchLinksOperation().execute(db).isEmpty,
                "terms": try !FetchRetrievalTermsOperation(status: .active).execute(db).isEmpty,
                "term counts": try !CountRetrievalTermsOperation().execute(db).isEmpty,
                "entities": try !LookupEntitiesOperation(name: nil, limit: 10).execute(db).isEmpty,
                "entity": try EntityExistsOperation(entity: "Lantern").execute(db),
                "flags": try !FetchFlaggedRowsOperation(flag: "reconsolidate", limit: 10).execute(db).isEmpty
            ]
        }
        
        #expect(shown.values.allSatisfy { isShown in !isShown }, "\(shown)")
    }
    
    @Test("what a text cites is not kept for a note that is away", arguments: [false, true])
    func keepsNoReference(rebuild: Bool) throws {
        // Given
        let references: () throws -> Int = {
            try home.read { db in try FetchLinksOperation(kind: .reference, includesAway: true).execute(db).count }
        }
        let before = try references()
        
        // When
        try takeAway("harbor")
        try index(rebuild: rebuild)
        
        // Then
        let after = try references()
        
        #expect(before == 1)
        #expect(after == 0)
    }
    
    @Test("a note that is back is found by its terms and has all that was kept of it", arguments: [false, true])
    func returnsWithWhatWasKept(rebuild: Bool) throws {
        // Given
        let before = try kept(of: "harbor")
        let file = home.layout.file(forId: "harbor")
        let contents = try Data(contentsOf: file)
        
        // When
        try takeAway("harbor")
        try index(rebuild: rebuild)
        try contents.write(to: file)
        try index(rebuild: rebuild)
        
        // Then
        #expect(try kept(of: "harbor") == before)
        #expect(before.values.allSatisfy { count in count > 0 }, "\(before)")
        
        let found = try home.read { db in
            try String.fetchAll(db, sql: "SELECT e.note_id FROM notes_fts f JOIN note_entries e ON e.id = f.rowid WHERE notes_fts MATCH 'enrich:zephyrine'")
        }
        
        #expect(found == ["harbor"])
    }
    
    @Test("a note made under the id of one that is away has nothing that was kept of that")
    func makesAnotherNote() throws {
        // Given
        try takeAway("harbor")
        try index(rebuild: false)
        
        // When
        home.createNote(id: "harbor", content: "## A\nanother\n")
        
        // Then
        let left = try kept(of: "harbor")
        let learned = try home.read { db in try FetchLinksOperation(kind: .cooccur, includesAway: true).execute(db) }
        
        #expect(learned.isEmpty)
        #expect(left["note_retrieval_terms"] == 0)
        #expect(left["ripple_flags"] == 0)
    }
    
    @Test("a deleted note comes back with nothing that was kept of another, away under its id")
    func restoresAnotherNote() throws {
        // Given
        #expect(home.apply(["op": "delete_note", "id": "harbor", "reason": "test", "force": true]).status == "ok")
        home.createNote(id: "harbor", content: "## A\nanother\n")
        try home.linkNotes("harbor", "other", kind: "cooccur")
        try takeAway("harbor")
        try index(rebuild: false)
        
        // When
        let result = home.apply(["op": "restore", "id": "harbor"])
        
        // Then
        let learned = try home.read { db in try FetchLinksOperation(kind: .cooccur, includesAway: true).execute(db) }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(learned.isEmpty)
    }
    
    @Test("a note put in the trash by hand comes back with what was kept of it")
    func restoresTheNoteThatIsAway() throws {
        // Given
        let trash = home.layout.cortexRoot.appendingPathComponent(".trash")
        
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try FileManager.default.moveItem(
            at: home.layout.file(forId: "harbor"),
            to: trash.appendingPathComponent("harbor.md")
        )
        try index(rebuild: false)
        
        // When
        let result = home.apply(["op": "restore", "id": "harbor"])
        
        // Then
        let learned = try home.read { db in try FetchLinksOperation(kind: .cooccur).execute(db) }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(learned.count == 1)
    }
    
    @Test("deleting a note that is away leaves nothing of it")
    func deletesWhatWasKept() throws {
        // Given
        try takeAway("harbor")
        try index(rebuild: false)
        
        // When
        let result = home.apply(["op": "delete_note", "id": "harbor", "reason": "test"])
        
        // Then
        let left = try kept(of: "harbor")
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(left.values.allSatisfy { count in count == 0 }, "\(left)")
    }
    
    @Test("a note that is away does not make the index disagree with the files")
    func verifiesWithAnAwayNote() throws {
        // Given
        try takeAway("harbor")
        try index(rebuild: false)
        
        // When
        let messages = try home.read { db in
            try IndexVerifier().verify(StoreTransaction(db), home.brain, level: .l3).msgs
        }
        
        // Then
        #expect(messages.isEmpty, "\(messages)")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func takeAway(_ id: String) throws {
        try FileManager.default.removeItem(at: home.layout.file(forId: id))
    }
    
    private func index(rebuild: Bool) throws {
        _ = try indexer.buildLocked(home.connection(), home.brain, rebuild: rebuild)
    }
    
    private func kept(of id: String) throws -> [String: Int] {
        try home.read { db in
            var counts: [String: Int] = [:]
            
            for table in ["note_usage", "note_events", "note_retrieval_terms", "ripple_flags"] {
                counts[table] = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table) WHERE note_id = ?", arguments: [id])
            }
            
            counts["note_links"] = try FetchLinksOperation(noteIds: [id], includesAway: true).execute(db).count
            
            return counts
        }
    }
}
