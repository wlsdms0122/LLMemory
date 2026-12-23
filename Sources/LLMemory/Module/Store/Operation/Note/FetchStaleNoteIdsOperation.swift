//
//  FetchStaleNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

struct FetchStaleNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> Set<String> {
        Set(try String.fetchAll(db, sql: "SELECT id FROM notes WHERE \(Policy.notSurface(""))"))
    }
    
    // MARK: - Private
}
