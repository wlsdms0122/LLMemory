//
//  NoteEntryTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit
import Testing
@testable import LLMemory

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
        // When
        try home.write { database in
            try RenameNoteIdentityOperation(from: "harbor.pier", to: "harbor.dock").execute(database)
        }
        
        // Then
        let found = try home.read { database in
            try SearchNotesFTSOperation(match: .prefixes(["zephyrine"]), limit: 5).execute(database)
        }
        
        #expect(found.map(\.id) == ["harbor.dock"])
    }
    
    // MARK: - Private
}
