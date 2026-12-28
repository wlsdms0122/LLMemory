//
//  DeleteNoteSourceOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct DeleteNoteSourceOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_source WHERE note_id = ?", arguments: [noteId])
    }
    
    // MARK: - Private
}
