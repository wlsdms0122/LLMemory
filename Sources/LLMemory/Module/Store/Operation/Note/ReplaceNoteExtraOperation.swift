//
//  ReplaceNoteExtraOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct ReplaceNoteExtraOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, [String: String])
    let noteId: String
    let extra: [String: String]
    
    // MARK: - Initializer
    init(noteId: String, extra: [String: String]) {
        self.noteId = noteId
        self.extra = extra
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_extra WHERE note_id = ?", arguments: [noteId])
        
        for (key, value) in extra {
            try db.execute(
                sql: "INSERT INTO note_extra (note_id, key, value) VALUES (?, ?, ?)",
                arguments: [noteId, key, value]
            )
        }
    }
    
    // MARK: - Private
}
