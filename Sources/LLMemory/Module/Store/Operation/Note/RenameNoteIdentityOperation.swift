//
//  RenameNoteIdentityOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// Gives a note another id, which no note may have, and everything that is kept of it with it. The search index follows no
/// id, so its rows go and indexing the note writes them again.
struct RenameNoteIdentityOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String)
    let from: String
    let to: String
    
    // MARK: - Initializer
    init(from: String, to: String) {
        self.from = from
        self.to = to
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM notes_fts WHERE id = ?", arguments: [from])
        try db.execute(sql: "UPDATE note_identities SET id = ? WHERE id = ?", arguments: [to, from])
    }
    
    // MARK: - Private
}
