//
//  PathIdInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/13/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("PathId Invariant Tests", .serialized)
struct PathIdInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a dot in the id is a directory separator, and the last label is the file")
    func idSpellsThePath() {
        // Given
        
        // When
        
        // Then
        #expect(home.layout.relativeFile(forId: "principles") == "cortex/principles.md")
        #expect(home.layout.relativeFile(forId: "a.b") == "cortex/a/b.md")
        #expect(home.layout.relativeFile(forId: "journal.2026.08.harbor-4")
            == "cortex/journal/2026/08/harbor-4.md")
    }
    
    @Test("reading the address back off the file returns the id it was built from")
    func pathAndIdAreInverses() {
        // Given
        
        // When
        
        // Then
        for id in ["principles", "a.b", "a.b.c.d", "journal.2026.08.harbor-4"] {
            #expect(home.layout.id(ofFile: home.layout.file(forId: id)) == id, "round trip broke for \(id)")
        }
        #expect(home.layout.id(ofFile: home.layout.cortexRoot.appendingPathComponent("a/b.c.md")) == nil)
    }
    
    @Test("only a dot-joined kebab id is an address: everything else is refused")
    func idSyntaxIsLabelsJoinedByDots() {
        // Given
        
        // When
        
        // Then
        for accepted in ["a", "a-b", "a.b", "a.b-c.d", "2026", "a.2026.08.x"] {
            #expect(NoteAddress.isID(accepted), "refused a valid address: \(accepted)")
        }
        
        for refused in ["", ".a", "a.", "a..b", "-a", "a.-b", "A.b", "a b", "a_b", "a/b", "a\n"] {
            #expect(!NoteAddress.isID(refused), "admitted an invalid address: \(refused)")
        }
    }
    
    @Test("re-addressing a node leaves the notes under its old address alone")
    func migrateDoesNotTouchNotesUnderTheOldAddress() throws {
        // Given
        #expect(home.createNote(id: "p.q", content: "## A\nparent\n").status == "ok")
        #expect(home.createNote(id: "p.q.r", content: "## A\nchild\n").status == "ok")
        
        // When
        let result = home.apply(["op": "migrate_note", "id": "p.q", "new_id": "p.moved"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(FileManager.default.fileExists(
            atPath: home.url.appendingPathComponent("cortex/p/q/r.md").path
        ), "the note under the old address must be untouched")
        
        let rows = try home.read { database in try FetchTreeOperation(prefix: "p").execute(database) }
        
        #expect(Set(rows.map(\.prefix)) == ["p.q", "p.moved"])
    }
    
    @Test("lint names the line of a file that gives an id")
    func lintNamesADeclaredId() throws {
        // Given
        let file = home.layout.file(forId: "harbor")
        try "---\nid: other\ntitle: t\n---\n\nwords\n".write(to: file, atomically: true, encoding: .utf8)
        _ = try Indexer().buildLocked(home.connection(), home.brain, rebuild: false)
        
        // When
        let faults = try home.readScope { db in try home.lintScanner.lintAll(db) }
            .filter { issue in issue.code == "file-fault" }
        
        // Then
        #expect(faults.count == 1)
        #expect(faults.first?.message.contains("cortex/harbor.md line 2") == true, "\(faults)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
