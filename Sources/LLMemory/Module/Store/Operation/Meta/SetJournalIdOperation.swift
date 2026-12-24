//
//  SetJournalIdOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

struct SetJournalIdOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    let id: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO meta (key, value) VALUES (?, ?)
            ON CONFLICT(key) DO UPDATE SET value = excluded.value
            """, arguments: [JournalKey.id, id])
    }
    
    // MARK: - Private
}
