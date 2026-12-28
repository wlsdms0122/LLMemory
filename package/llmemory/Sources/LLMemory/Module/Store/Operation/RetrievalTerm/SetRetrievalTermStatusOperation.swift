//
//  SetRetrievalTermStatusOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct SetRetrievalTermStatusOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (RetrievalTerm, RetrievalTermStatus, String?, Int)
    let term: RetrievalTerm
    let status: RetrievalTermStatus
    let rejectReason: String?
    let validatedAt: Int
    
    // MARK: - Initializer
    init(term: RetrievalTerm, status: RetrievalTermStatus, rejectReason: String? = nil, validatedAt: Int) {
        self.term = term
        self.status = status
        self.rejectReason = rejectReason
        self.validatedAt = validatedAt
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            UPDATE note_retrieval_terms
            SET status = ?, reject_reason = ?, validated_at = ?
            WHERE note_id = ? AND kind = ? AND term = ?
            """, arguments: [status.rawValue, rejectReason, validatedAt, term.noteId, term.kind, term.term])
    }
    
    // MARK: - Private
}
