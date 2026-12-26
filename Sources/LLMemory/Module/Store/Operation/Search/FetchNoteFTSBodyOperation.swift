//
//  FetchNoteFTSBodyOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// The text of a note as its file held it when it was last read.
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
        guard let head = try FetchNoteFTSEntriesOperation(noteId: noteId).execute(db).first else { return nil }
        
        return try String.fetchOne(db, sql: "SELECT body FROM notes_fts WHERE rowid = ?", arguments: [head])
    }
    
    // MARK: - Private
}
