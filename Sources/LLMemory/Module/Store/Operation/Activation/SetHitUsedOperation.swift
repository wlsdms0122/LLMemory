//
//  SetHitUsedOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct SetHitUsedOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, String, Int)
    let id: Int
    let signal: String
    let usedAt: Int
    
    // MARK: - Initializer
    init(id: Int, signal: String, usedAt: Int) {
        self.id = id
        self.signal = signal
        self.usedAt = usedAt
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(
            sql: "UPDATE retrieval_notes SET used_signal = ?, used_at = ? WHERE id = ?",
            arguments: [signal, usedAt, id]
        )
    }
    
    // MARK: - Private
}
