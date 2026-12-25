//
//  InsertActivityWindowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct InsertActivityWindowOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String?, Int)
    let label: String?
    let endedAt: Int
    
    // MARK: - Initializer
    init(label: String?, endedAt: Int) {
        self.label = label
        self.endedAt = endedAt
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        try db.execute(
            sql: "INSERT INTO activity_windows (label, ended_at) VALUES (?, ?)",
            arguments: [label, endedAt]
        )
        
        return Int(db.lastInsertedRowID)
    }
    
    // MARK: - Private
}
