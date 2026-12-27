//
//  FetchConfigRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Every committed config row, keyed the way a caller spells a config key.
/// All three config operations take that spelling and add the stored prefix
/// themselves, so the prefix never travels in a signature.
///
/// A NULL value comes back as a present nil: the brain unset that key on
/// purpose, which is not the same as never having written it. How a cache
/// keeps those two apart is the cache's problem, not this row's.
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
