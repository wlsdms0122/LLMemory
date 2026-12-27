//
//  SetMetaValueOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Writes the row alone. What a brain caches of its configuration is read again when the scope commits.
struct SetMetaValueOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String)
    let key: String
    let value: String
    
    // MARK: - Initializer
    init(key: String, value: String) {
        self.key = key
        self.value = value
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO meta (key, value) VALUES (?, ?)
            ON CONFLICT(key) DO UPDATE SET value = excluded.value
            """, arguments: [key, value])
    }
    
    // MARK: - Private
}
