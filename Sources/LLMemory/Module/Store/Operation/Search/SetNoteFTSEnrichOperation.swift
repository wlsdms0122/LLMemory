//
//  SetNoteFTSEnrichOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct SetNoteFTSEnrichOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String)
    let noteId: String
    let enrich: String
    
    // MARK: - Initializer
    init(noteId: String, enrich: String) {
        self.noteId = noteId
        self.enrich = enrich
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        guard let head = try FetchNoteFTSEntriesOperation(noteId: noteId).execute(db).first else { return }
        
        try db.execute(
            sql: "UPDATE notes_fts SET enrich = ? WHERE rowid = ? AND section = ''",
            arguments: [enrich, head]
        )
    }
    
    // MARK: - Private
}
