//
//  PruneActivityWindowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// Deletes the windows that ended before a time, and what was retrieved in them.
struct PruneActivityWindowsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = Int
    let endedBefore: Int
    
    // MARK: - Initializer
    init(endedBefore: Int) {
        self.endedBefore = endedBefore
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        try db.execute(sql: "DELETE FROM activity_windows WHERE ended_at < ?", arguments: [endedBefore])
        
        return db.changesCount
    }
    
    // MARK: - Private
}
