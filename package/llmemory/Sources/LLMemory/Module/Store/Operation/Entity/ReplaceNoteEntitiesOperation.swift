//
//  ReplaceNoteEntitiesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

struct ReplaceNoteEntitiesOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, [String])
    let noteId: String
    let entities: [String]
    
    // MARK: - Initializer
    init(noteId: String, entities: [String]) {
        self.noteId = noteId
        self.entities = entities
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_entities WHERE note_id = ?", arguments: [noteId])
        
        for entity in entities {
            try db.execute(
                sql: "INSERT OR IGNORE INTO note_entities (note_id, entity) VALUES (?, ?)",
                arguments: [noteId, entity]
            )
        }
    }
    
    // MARK: - Private
}
