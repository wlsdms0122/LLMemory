//
//  StampNoteLifecycleOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Dates an authored write. A new note is created now; any other keeps the creation time it has.
struct StampNoteLifecycleOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, Int, Bool)
    let noteId: String
    let now: Int
    let isNew: Bool
    
    // MARK: - Initializer
    init(noteId: String, now: Int, isNew: Bool) {
        self.noteId = noteId
        self.now = now
        self.isNew = isNew
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "UPDATE notes SET edited_at = ? WHERE id = ?", arguments: [now, noteId])
        try db.execute(sql: """
            INSERT INTO note_usage (note_id, created_at) VALUES (?, ?)
            ON CONFLICT(note_id) DO UPDATE SET created_at = excluded.created_at
            WHERE ? OR note_usage.created_at = 0
            """, arguments: [noteId, now, isNew ? 1 : 0])
    }
    
    // MARK: - Private
}
