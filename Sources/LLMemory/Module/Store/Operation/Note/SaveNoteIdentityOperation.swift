//
//  SaveNoteIdentityOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

struct SaveNoteIdentityOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = NoteIdentity
    let identity: NoteIdentity
    
    // MARK: - Initializer
    init(_ identity: NoteIdentity) {
        self.identity = identity
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO note_identities (id, created_at, edited_at, said_hash) VALUES (?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              created_at = excluded.created_at, edited_at = excluded.edited_at, said_hash = excluded.said_hash
            """, arguments: [identity.id, identity.createdAt, identity.editedAt, identity.saidHash])
    }
    
    // MARK: - Private
}
