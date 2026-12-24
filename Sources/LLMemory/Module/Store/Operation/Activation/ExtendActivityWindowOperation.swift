//
//  ExtendActivityWindowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Counts one more query into a window and stretches it to the time of that query.
struct ExtendActivityWindowOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, Int)
    let id: Int
    let ts: Int
    
    // MARK: - Initializer
    init(id: Int, ts: Int) {
        self.id = id
        self.ts = ts
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            UPDATE activity_windows SET ended_at = MAX(ended_at, ?), query_count = query_count + 1
            WHERE id = ?
            """, arguments: [ts, id])
    }
    
    // MARK: - Private
}
