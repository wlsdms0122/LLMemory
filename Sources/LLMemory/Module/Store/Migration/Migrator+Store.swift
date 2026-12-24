//
//  Migrator+Store.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import SQLiteKit

extension Migrator {
    /// The history of the store's schema.
    static let store = Migrator([
        Migration1()
    ])
}
