//
//  ReplaceNoteTagsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Replaces a note's tags, each stored as it is written.
struct ReplaceNoteTagsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, [String])
    let noteId: String
    let tags: [String]
    
    // MARK: - Initializer
    init(noteId: String, tags: [String]) {
        self.noteId = noteId
        self.tags = tags
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM tags WHERE note_id = ?", arguments: [noteId])
        
        for tag in tags {
            try db.execute(
                sql: "INSERT OR IGNORE INTO tags (note_id, tag) VALUES (?, ?)",
                arguments: [noteId, tag]
            )
        }
    }
    
    // MARK: - Private
}
