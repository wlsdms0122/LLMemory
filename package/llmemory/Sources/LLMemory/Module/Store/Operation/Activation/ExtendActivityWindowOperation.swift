//
//  ExtendActivityWindowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Stretches a window to the time of one more retrieval.
struct ExtendActivityWindowOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, Int)
    let id: Int
    let endedAt: Int
    
    // MARK: - Initializer
    init(id: Int, endedAt: Int) {
        self.id = id
        self.endedAt = endedAt
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(
            sql: "UPDATE activity_windows SET ended_at = MAX(ended_at, ?) WHERE id = ?",
            arguments: [endedAt, id]
        )
    }
    
    // MARK: - Private
}
