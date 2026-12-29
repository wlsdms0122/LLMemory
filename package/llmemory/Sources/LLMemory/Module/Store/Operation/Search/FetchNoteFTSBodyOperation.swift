//
//  FetchNoteFTSBodyOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// The text of a note as its file held it when it was last read, in the composed form the index keeps.
struct FetchNoteFTSBodyOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> String? {
        try String.fetchOne(
            db,
            sql: "SELECT body FROM notes_fts WHERE rowid = (SELECT id FROM note_entries WHERE note_id = ? AND section = '')",
            arguments: [noteId]
        )
    }
    
    // MARK: - Private
}
