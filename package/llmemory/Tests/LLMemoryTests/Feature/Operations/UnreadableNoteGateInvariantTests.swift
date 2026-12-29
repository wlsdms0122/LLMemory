//
//  UnreadableNoteGateInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("UnreadableNoteGateInvariant Tests", .serialized)
struct UnreadableNoteGateInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private var trashLookup: TrashedNoteLookup { TrashedNoteLookup(layout: home.layout) }
    
    private let noteFile = NoteFile()
    
    private var detector: CandidateDetector { home.candidateDetector }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the two read surfaces differ on absence and agree on corruption")
    func theTwoReadSurfacesDifferOnAbsenceAndAgreeOnCorruption() throws {
        // Given
        let absent = home.url.appendingPathComponent("cortex/nope.md")
        let unreadable = home.url.appendingPathComponent("cortex/here.md")
        
        try "words\n".write(to: unreadable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: unreadable.path)
        
        // When
        
        // Then
        #expect(try noteFile.readNoteIfPresent(at: absent) == nil, "absence is an answer, not an error")
        #expect(throws: (any Error).self) { try noteFile.requireNote(at: absent) }
        #expect(throws: (any Error).self) { try noteFile.readNoteIfPresent(at: unreadable) }
        #expect(throws: (any Error).self) { try noteFile.requireNote(at: unreadable) }
    }
    
    @Test("a dry run refuses a file with a fault, and names the line")
    func dryRunNamesTheFault() async throws {
        // Given
        home.createNote(id: "harbor")
        
        try "---\ntitle: t\ntags: x\n---\n\nwords\n"
            .write(to: try home.indexedPath(of: "harbor"), atomically: true, encoding: .utf8)
        
        // When
        let result = try await home.dryRun([["op": "set_frontmatter", "id": "harbor", "fields": ["title": "u"]]])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error?.contains("cortex/harbor.md line 3") == true)
    }
    
    @Test("a template edit is refused when a document it governs cannot be read")
    func templateGateRefusesToPassAnUnreadableDocument() throws {
        // Given
        try seedTemplate(id: "tpl-u", documentId: "doc-u")
        
        _ = try corrupt(id: "doc-u")
        
        // When
        let result = home.apply([
            "op": "patch_section", "id": "tpl-u", "section": "# A",
            "action": "append", "content": "extra guidance."
        ])
        
        // Then
        #expect(result.status == "rejected", "the template edit committed over a document it could not read")
        #expect(result.error.contains("doc-u"), "unexpected: \(result.error)")
        #expect(result.error.contains("unverifiable"), "unexpected: \(result.error)")
    }
    
    @Test("integrity level 1 reports a note that is present but unreadable, not only a missing one")
    func integrityL1ReportsUnreadableNotOnlyMissing() throws {
        // Given
        home.createNote(id: "il1-ok")
        home.createNote(id: "il1-bad")
        
        _ = try corrupt(id: "il1-bad")
        
        // When
        let issues = try home.read { database in try CorpusReconciler().checkFilesPresent(StoreTransaction(database), home.brain).issues }
        
        // Then
        #expect(issues.contains { issue in issue.contains("il1-bad") && issue.contains("unreadable") },
            "a present-but-unparseable note passed every fileExists guard: \(issues)")
        #expect(!issues.contains { issue in issue.contains("il1-ok") })
    }
    
    @Test("the FTS sweep refills what it can and names what it could not read")
    func ftsReconcileReportsWhatItCouldNotRefill() throws {
        // Given
        home.createNote(id: "fts-ok")
        home.createNote(id: "fts-bad")
        
        _ = try corrupt(id: "fts-bad")
        
        // When
        let output = try home.write { database -> (refilled: Int, unreadable: [String]) in
            try database.execute(sql: "DELETE FROM note_entries WHERE note_id IN ('fts-ok','fts-bad')")
            
            return try CorpusReconciler().reconcileSearchIndex(StoreTransaction(database), home.brain)
        }
        
        // Then
        #expect(output.refilled == 1, "one bad note must not stop the sweep")
        #expect(output.unreadable.count == 1 && output.unreadable[0].contains("fts-bad"),
            "the skip was reported as a completed reconcile: \(output)")
    }
    
    @Test("restore tells 'not in trash' apart from 'cannot read what is in trash'")
    func restoreDistinguishesNotInTrashFromCannotRead() throws {
        // Given
        home.createNote(id: "tr-gone")
        
        #expect(home.apply(["op": "delete_note", "id": "tr-gone", "reason": "test"]).status == "ok")
        
        // When
        let missing = home.apply(["op": "restore", "id": "tr-never"])
        
        // Then
        #expect(missing.status != "ok")
        #expect(missing.error.contains("not in trash"), "unexpected: \(missing.error)")
        
        // Given
        let trashed = try #require(try trashLookup.findTrashedFile("tr-gone")?.url)
        
        try "---\ntags: x\n---\n".write(to: trashed, atomically: true, encoding: .utf8)
        
        // When
        let blind = home.apply(["op": "restore", "id": "tr-gone"])
        
        // Then
        #expect(blind.status != "ok")
        #expect(blind.error.contains("cannot resolve"), "unexpected: \(blind.error)")
    }
    
    @Test("one corrupt file in trash does not block restoring anything else")
    func oneCorruptTrashFileDoesNotBlockOtherRestores() throws {
        // Given
        for id in ["tr-a", "tr-b"] {
            home.createNote(id: id)
            
            #expect(home.apply(["op": "delete_note", "id": id, "reason": "test"]).status == "ok")
        }
        
        let corrupted = try #require(try trashLookup.findTrashedFile("tr-a")?.url)
        
        try "---\ntags: x\n---\n".write(to: corrupted, atomically: true, encoding: .utf8)
        
        // When
        let result = home.apply(["op": "restore", "id": "tr-b"])
        
        // Then
        #expect(result.status == "ok",
            "a corrupt neighbour in trash blocked an unrelated restore: \(result.error)")
    }
    
    @Test("a file that cannot be read, or is not there, is not indexed")
    func reindexRefusesWhatItCannotRead() throws {
        // Given
        home.createNote(id: "harbor")
        
        let file = try corrupt(id: "harbor")
        
        // When
        
        // Then
        #expect(throws: NoteUnreadable.self) { try home.reindexFile(at: file) }
        
        try FileManager.default.removeItem(at: file)
        
        #expect(throws: NoteUnreadable.self) { try home.reindexFile(at: file) }
    }
    
    @Test("a note whose file cannot be read keeps the neighbors its words gave when they were read")
    func anUnreadableFileLeavesTheNeighborsAsTheyWere() throws {
        // Given
        home.createNote(id: "garden.rose", content: "## A\nred petals\n")
        home.createNote(id: "garden.pond", content: "## A\nred petals on water\n")
        
        let known = try home.readScope { db in try home.neighborFinder.neighbors(db, of: "garden.rose", limit: 3) }
        
        _ = try corrupt(id: "garden.rose")
        
        // When
        let found = try home.readScope { db in try home.neighborFinder.neighbors(db, of: "garden.rose", limit: 3) }
        
        // Then
        #expect(known.map(\.id) == ["garden.pond"])
        #expect(found.map(\.id) == known.map(\.id))
        #expect(found.map(\.score) == known.map(\.score))
    }
    
    @Test("a search for candidates goes on past a note that cannot be read")
    func corpusSweepsSurviveOneUnreadableNote() throws {
        // Given
        let large = "## A\n" + String(repeating: "word ", count: 500) + "\n## B\n"
            + String(repeating: "text ", count: 500) + "\n## C\nx\n## D\ny\n"
        
        home.createNote(id: "sw-ok", tags: ["flow", "t1", "t2"], content: large, fields: ["entities": ["lantern"]])
        home.createNote(id: "sw-bad", tags: ["flow", "t1", "t2"], content: large, fields: ["entities": ["lantern"]])
        
        _ = try corrupt(id: "sw-bad")
        
        // When
        try home.readScope { db in
            let split = try detector.splitCandidates(db)
            
            // Then
            #expect(split.contains { candidate in candidate.id == "sw-ok" },
                "the readable note fell out of the sweep")
            #expect(!split.contains { candidate in candidate.id == "sw-bad" },
                "an unreadable note was sketched anyway")
            
            #expect(try detector.clusters(db).first?.members.map(\.id) == ["sw-bad", "sw-ok"])
            
            _ = try detector.missingEdges(db)
            _ = try detector.nearDuplicates(db)
        }
    }
    
    @Test("restore refuses rather than bring back an older body behind a corrupt newer one")
    func restoreRefusesWhenACorruptFileMayBeTheNewerIncarnation() throws {
        // Given
        home.createNote(id: "tn-x", content: "## A\nfirst\n")
        
        #expect(home.apply(["op": "delete_note", "id": "tn-x", "reason": "test"]).status == "ok")
        
        let first = try #require(try trashLookup.findTrashedFile("tn-x")?.url)
        
        home.createNote(id: "tn-x", content: "## A\nsecond\n")
        
        #expect(home.apply(["op": "delete_note", "id": "tn-x", "reason": "test"]).status == "ok")
        
        let second = try #require(try trashLookup.findTrashedFile("tn-x")?.url)
        
        #expect(second != first, "the two incarnations collapsed onto one file")
        
        try "---\ntags: x\n---\n".write(to: second, atomically: true, encoding: .utf8)
        
        // When
        let result = home.apply(["op": "restore", "id": "tn-x"])
        
        // Then
        #expect(result.status != "ok", "restore brought back an older version behind a corrupt newer one")
        #expect(result.error.contains("older version"), "unexpected: \(result.error)")
    }
    
    // MARK: - Public
    // MARK: - Private
    @discardableResult
    private func corrupt(id: String) throws -> URL {
        let file = try home.indexedPath(of: id)
        
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
        
        return file
    }
    
    private func seedTemplate(id templateId: String, documentId: String) throws {
        #expect(home.apply([
            "op": "create_note", "id": templateId, "title": "template",
            "summary": "summary", "tags": ["template"],
            "content": "# A\nguidance A.\n# B\nguidance B."
        ]).status == "ok")
        #expect(home.apply([
            "op": "create_note", "id": documentId, "title": "document",
            "summary": "summary", "tags": ["flow"], "template": templateId,
            "content": "# A\nx\n# B\ny\n"
        ]).status == "ok")
    }
}
