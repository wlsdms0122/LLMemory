//
//  FetchMetaValueOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import SQLiteKit

struct FetchMetaValueOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let key: String
    
    // MARK: - Initializer
    init(key: String) {
        self.key = key
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> String? {
        try String.fetchOne(db, sql: "SELECT value FROM meta WHERE key = ?", arguments: [key])
    }
    
    // MARK: - Private
}
