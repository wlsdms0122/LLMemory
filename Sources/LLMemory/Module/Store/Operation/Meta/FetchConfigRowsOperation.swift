//
//  FetchConfigRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Every committed config row, keyed without the stored `ConfigKey.prefix`, as a caller spells a config key. A NULL
/// value comes back as a present nil. It marks a key that was unset, which is not the same as a key that was never
/// written, so keep the two apart.
struct FetchConfigRowsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> [String: String?] {
        // The prefix is matched as bytes: LIKE folds case and reads `_` as a wildcard.
        try Row.fetchAll(
            db,
            sql: "SELECT key, value FROM meta WHERE substr(key, 1, ?) = ?",
            arguments: [ConfigKey.prefix.count, ConfigKey.prefix]
        )
            .reduce(into: [:]) { rows, row in
                let key: String = row["key"]
                
                rows.updateValue(row["value"], forKey: String(key.dropFirst(ConfigKey.prefix.count)))
            }
    }
    
    // MARK: - Private
}
