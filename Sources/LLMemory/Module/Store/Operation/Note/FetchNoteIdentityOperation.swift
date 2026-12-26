//
//  FetchNoteIdentityOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

struct FetchNoteIdentityOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> NoteIdentity? {
        try Row.fetchOne(
            db,
            sql: "SELECT id, created_at, edited_at, said_hash FROM note_identities WHERE id = ?",
            arguments: [noteId]
        )
            .map { row in
                NoteIdentity(
                    id: row["id"],
                    createdAt: row["created_at"],
                    editedAt: row["edited_at"],
                    saidHash: row["said_hash"]
                )
            }
    }
    
    // MARK: - Private
}
