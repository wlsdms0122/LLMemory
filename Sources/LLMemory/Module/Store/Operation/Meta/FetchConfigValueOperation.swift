//
//  FetchConfigValueOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

// One committed config row. Config answers from the warmed cache, which is
// the right answer everywhere except inside the write that is setting the
// value — there the row is ahead of the cache, so the row is what is asked.
struct FetchConfigValueOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, String)
    let key: String
    let defaultValue: String

    // MARK: - Initializer
    init(key: String, default defaultValue: String) {
        self.key = key
        self.defaultValue = defaultValue
    }

    // MARK: - Public
    func execute(_ db: Database) throws -> String {
        try String.fetchOne(
            db,
            sql: "SELECT value FROM meta WHERE key = ?",
            arguments: [ConfigKey.prefix + key]
        ) ?? defaultValue
    }

    // MARK: - Private
}
