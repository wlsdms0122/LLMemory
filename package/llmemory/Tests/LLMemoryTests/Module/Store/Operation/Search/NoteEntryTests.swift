//
//  NoteEntryTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Note Entry Tests")
struct NoteEntryTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "harbor.pier", content: "## Rope\nzephyrine\n")
        home.createNote(id: "harbor.lamp", content: "## Light\ndusk\n")
    }
    
    // MARK: - Test
    @Test("the words of a note go with it, however it goes", arguments: [
        "DELETE FROM notes WHERE id = 'harbor.pier'",
        "DELETE FROM note_identities WHERE id = 'harbor.pier'"
    ])
    func wordsGoWithTheNote(deletion: String) throws {
        // Given
        
        // When
        try home.write { database in try database.execute(sql: deletion) }
        
        // Then
        let (words, entries) = try home.read { database in
            (
                try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM notes_fts") ?? 0,
                try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM note_entries") ?? 0
            )
        }
        
        #expect(words == 2)
        #expect(entries == 2)
    }
    
    @Test("a note is found by its words under the id it was given last")
    func wordsFollowTheId() throws {
        // Given
        
        // When
        try home.write { database in
            try RenameNoteIdentityOperation(from: "harbor.pier", to: "harbor.dock").execute(database)
        }
        
        // Then
        let found = try home.read { database in
            try SearchNotesFTSOperation(match: .terms([FTSTerm(prefix: "zephyrine", words: [])]), limit: 5).execute(database)
        }
        
        #expect(found.map(\.id) == ["harbor.dock"])
    }
    
    @Test("a note indexed again has the entries it has now and no other")
    func indexingAgainReplacesEveryEntry() throws {
        // Given
        
        // When
        try home.overwriteBody(of: "harbor.pier", with: "## Rope\nquartz\n\n## Bell\nquartz\n")
        try home.reindexNote(id: "harbor.pier")
        
        // Then
        let (sections, stale) = try home.read { database in
            (
                try String.fetchAll(database, sql: "SELECT section FROM note_entries WHERE note_id = 'harbor.pier' ORDER BY id"),
                try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM notes_fts WHERE notes_fts MATCH 'zephyrine'") ?? 0
            )
        }
        
        #expect(sections == ["", "## Rope", "## Bell"])
        #expect(stale == 0)
    }
    
    // MARK: - Public
    // MARK: - Private
}
