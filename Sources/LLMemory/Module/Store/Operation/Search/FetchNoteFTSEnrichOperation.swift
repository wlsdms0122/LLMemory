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
        guard let head = try FetchNoteFTSEntriesOperation(noteId: noteId).execute(db).first else { return "" }
        
        return try String.fetchOne(
            db,
            sql: "SELECT enrich FROM notes_fts WHERE rowid = ? AND section = ''",
            arguments: [head]
        ) ?? ""
    }
    
    // MARK: - Private
}
