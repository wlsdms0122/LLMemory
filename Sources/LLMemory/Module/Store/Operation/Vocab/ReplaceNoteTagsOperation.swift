//
//  ReplaceNoteTagsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

/// Replaces a note's tags, each stored under the tag its alias stands for.
struct ReplaceNoteTagsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, [String], Int)
    let noteId: String
    let tags: [String]
    let now: Int
    
    // MARK: - Initializer
    init(noteId: String, tags: [String], now: Int) {
        self.noteId = noteId
        self.tags = tags
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM tags WHERE note_id = ?", arguments: [noteId])
        
        for tag in tags {
            let canonical = try CanonicalizeTagOperation(tag: tag).execute(db)
            
            try EnsureTagOperation(tag: canonical, now: now).execute(db)
            try db.execute(
                sql: "INSERT OR IGNORE INTO tags (note_id, tag) VALUES (?, ?)",
                arguments: [noteId, canonical]
            )
        }
    }
    
    // MARK: - Private
}
