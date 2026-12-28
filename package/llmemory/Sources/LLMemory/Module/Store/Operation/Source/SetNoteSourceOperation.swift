//
//  SetNoteSourceOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Stores a note's source hashes as its fresh baseline.
struct SetNoteSourceOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String)
    let noteId: String
    let sourceHash: String
    let declarationHash: String
    
    // MARK: - Initializer
    init(noteId: String, sourceHash: String, declarationHash: String) {
        self.noteId = noteId
        self.sourceHash = sourceHash
        self.declarationHash = declarationHash
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO note_source (note_id, source_hash, source_stale, decl_hash)
            VALUES (?, ?, 0, ?)
            ON CONFLICT(note_id) DO UPDATE SET
              source_hash = excluded.source_hash,
              source_stale = 0, decl_hash = excluded.decl_hash
            """, arguments: [noteId, sourceHash, declarationHash])
    }
    
    // MARK: - Private
}
