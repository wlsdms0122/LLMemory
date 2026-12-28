//
//  FetchNoteFTSEnrichOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The enrich cell as the index row holds it. What it should hold is `FetchNoteEnrichTextOperation`.
struct FetchNoteFTSEnrichOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> String {
        try String.fetchOne(
            db,
            sql: "SELECT enrich FROM notes_fts WHERE rowid = (SELECT id FROM note_entries WHERE note_id = ? AND section = '')",
            arguments: [noteId]
        ) ?? ""
    }
    
    // MARK: - Private
}
