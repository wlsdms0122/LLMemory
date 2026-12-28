//
//  NoteTimeTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/26/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Note Time Tests", .serialized)
struct NoteTimeTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "garden.rose")
        
        try home.write { database in
            try database.execute(sql: "UPDATE note_identities SET created_at = 100, edited_at = 200")
        }
    }
    
    // MARK: - Test
    @Test("making the index anew from files written again leaves both times")
    func rebuilding() throws {
        // Given
        let file = try home.indexedPath(of: "garden.rose")
        try Data(contentsOf: file).write(to: file)
        
        // When
        _ = try Indexer().buildLocked(home.connection(), home.brain, rebuild: true)
        
        // Then
        #expect(try times(of: "garden.rose") == [100, 200])
    }
    
    @Test("a tag that is renamed changes no note")
    func renamingATag() throws {
        // Given
        
        // When
        let result = home.apply(["op": "rename_tag", "from_tag": "flow", "to_tag": "stream"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try times(of: "garden.rose") == [100, 200])
    }
    
    @Test("a note that is brought back after it was deleted is made then")
    func restoring() throws {
        // Given
        home.apply(["op": "delete_note", "id": "garden.rose", "reason": "test"])
        
        // When
        let result = home.apply(["op": "restore", "id": "garden.rose"])
        
        // Then
        let times = try times(of: "garden.rose")
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(times.allSatisfy { time in time >= home.now }, "\(times)")
    }
    
    @Test("a note that is brought back has nothing of one that is away under its id")
    func restoringOverOneAway() throws {
        // Given
        home.apply(["op": "delete_note", "id": "garden.rose", "reason": "test"])
        home.createNote(id: "garden.rose")
        home.apply(["op": "flag", "id": "garden.rose", "kind": "reconsolidate", "reason": "why"])
        try FileManager.default.removeItem(at: home.layout.file(forId: "garden.rose"))
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        let result = home.apply(["op": "restore", "id": "garden.rose"])
        
        // Then
        let kinds = try home.read { database in
            try String.fetchAll(database, sql: "SELECT kind FROM note_events WHERE note_id = 'garden.rose'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(kinds == ["restored"])
    }
    
    @Test("a note whose file is a link was edited when what it leads to was written")
    func followingALink() throws {
        // Given
        let file = try home.indexedPath(of: "garden.rose")
        let outside = home.url.appendingPathComponent("outside.md")
        
        try FileManager.default.moveItem(at: file, to: outside)
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: outside)
        try Data((String(contentsOf: outside, encoding: .utf8) + "more\n").utf8).write(to: outside)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 300)],
            ofItemAtPath: outside.path
        )
        
        // When
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // Then
        #expect(try times(of: "garden.rose") == [100, 300])
    }
    
    @Test("the time of a file is cut down to a whole second")
    func cuttingToASecond() throws {
        // Given
        let file = try home.indexedPath(of: "garden.rose")
        
        try Data((String(contentsOf: file, encoding: .utf8) + "more\n").utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 300.9)], ofItemAtPath: file.path)
        
        // When
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // Then
        #expect(try times(of: "garden.rose") == [100, 300])
    }
    
    @Test("a list and the statistics of a note give the times it has")
    func givenBack() throws {
        // Given
        
        // When
        let row = try #require(try home.read { database in try ListNoteRowsOperation(.init()).execute(database) }.first)
        let stats = try #require(try home.read { database in
            try NoteStatsOperation(id: "garden.rose", linkCount: 0).execute(database)
        })
        
        // Then
        #expect(row.createdAt == 100)
        #expect(row.editedAt == 200)
        #expect(stats.createdAt == 100)
        #expect(stats.editedAt == 200)
    }
    
    @Test("a request that fails leaves both times")
    func failing() throws {
        // Given
        
        // When
        let result = home.apply([
            ["op": "patch_section", "id": "garden.rose", "section": "## A", "action": "append", "content": "more"],
            ["op": "patch_section", "id": "garden.rose", "section": "## None", "action": "append", "content": "more"]
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(try times(of: "garden.rose") == [100, 200])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func times(of id: String) throws -> [Int] {
        try home.read { database in
            let note = try #require(try FetchNoteCatalogOperation(ids: [id]).execute(database)[id])
            
            return [note.createdAt, note.editedAt]
        }
    }
}
