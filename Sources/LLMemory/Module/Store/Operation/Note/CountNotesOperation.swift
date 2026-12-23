//
//  CountNotesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

struct CountNotesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM notes") ?? 0
    }
    
    // MARK: - Private
}
