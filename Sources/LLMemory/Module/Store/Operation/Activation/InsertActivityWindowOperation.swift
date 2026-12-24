//
//  InsertActivityWindowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct InsertActivityWindowOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, String?)
    let startedAt: Int
    let label: String?
    
    // MARK: - Initializer
    init(startedAt: Int, label: String?) {
        self.startedAt = startedAt
        self.label = label
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        try db.execute(sql: """
            INSERT INTO activity_windows (started_at, ended_at, label, query_count)
            VALUES (?, ?, ?, 0)
            """, arguments: [startedAt, startedAt, label])
        
        return Int(db.lastInsertedRowID)
    }
    
    // MARK: - Private
}
