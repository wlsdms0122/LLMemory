//
//  SetConfigValueOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

// Writes the row and only the row. The parameter caches catch up when the
// scope commits, so nothing here has to keep them in step.
struct SetConfigValueOperation: StoreOperation {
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
            """, arguments: [ConfigKey.prefix + key, value])
    }

    // MARK: - Private
}
