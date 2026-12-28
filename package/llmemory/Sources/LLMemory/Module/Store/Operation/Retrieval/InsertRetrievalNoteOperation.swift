//
//  InsertRetrievalNoteOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// Adds a note to a retrieval, as ended when it is gone by now.
struct InsertRetrievalNoteOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, RetrievalNoteRole, String, Int?)
    let retrievalId: Int
    let role: RetrievalNoteRole
    let noteId: String
    let words: Int?
    
    // MARK: - Initializer
    init(retrievalId: Int, role: RetrievalNoteRole, noteId: String, words: Int?) {
        self.retrievalId = retrievalId
        self.role = role
        self.noteId = noteId
        self.words = words
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO retrieval_notes (retrieval_id, role, recorded_id, note_id, words)
            VALUES (?, ?, ?, (SELECT id FROM note_identities WHERE id = ?), ?)
            """, arguments: [retrievalId, role.rawValue, noteId, noteId, words])
    }
    
    // MARK: - Private
}
