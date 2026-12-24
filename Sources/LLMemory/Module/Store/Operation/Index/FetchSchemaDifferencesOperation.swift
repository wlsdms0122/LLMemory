//
//  FetchSchemaDifferencesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// How far the open database is from the schema its migrations describe.
struct FetchSchemaDifferencesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> [SchemaDifference] {
        try Schema(db).differences(from: SQLiteStorage.migrator.schema())
    }
    
    // MARK: - Private
}
