//
//  CheckSchemaShapeOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

struct CheckSchemaShapeOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = [any StoreMigration]
    let migrations: [any StoreMigration]
    
    // MARK: - Initializer
    init(migrations: [any StoreMigration]) {
        self.migrations = migrations
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try SchemaShape(migrations: migrations).check(db)
    }
    
    // MARK: - Private
}
