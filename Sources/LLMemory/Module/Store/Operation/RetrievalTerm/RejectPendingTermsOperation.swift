//
//  RejectPendingTermsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

/// Rejects every term still pending that was created at `createdUntil` or earlier.
struct RejectPendingTermsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, String, Int)
    let createdUntil: Int
    let rejectReason: String
    let validatedAt: Int
    
    // MARK: - Initializer
    init(createdUntil: Int, rejectReason: String, validatedAt: Int) {
        self.createdUntil = createdUntil
        self.rejectReason = rejectReason
        self.validatedAt = validatedAt
    }
    
    // MARK: - Public
    @discardableResult
    func execute(_ db: Database) throws -> Int {
        try db.execute(sql: """
            UPDATE note_retrieval_terms
            SET status = 'rejected', reject_reason = ?, validated_at = ?
            WHERE status = 'pending' AND created_at <= ?
            """, arguments: [rejectReason, validatedAt, createdUntil])
        
        return db.changesCount
    }
    
    // MARK: - Private
}
