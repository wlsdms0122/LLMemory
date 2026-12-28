//
//  ReplaceNoteActionsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct ReplaceNoteActionsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, [String])
    let noteId: String
    let actions: [String]
    
    // MARK: - Initializer
    init(noteId: String, actions: [String]) {
        self.noteId = noteId
        self.actions = actions
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_actions WHERE note_id = ?", arguments: [noteId])
        
        for action in actions {
            try db.execute(
                sql: "INSERT OR IGNORE INTO note_actions (note_id, action) VALUES (?, ?)",
                arguments: [noteId, action]
            )
        }
    }
    
    // MARK: - Private
}
