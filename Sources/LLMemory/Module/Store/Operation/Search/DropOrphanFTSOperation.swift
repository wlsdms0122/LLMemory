//
//  DropOrphanFTSOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

/// Removes the search rows of every id that has no note.
struct DropOrphanFTSOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM notes_fts WHERE id NOT IN (SELECT id FROM notes)")
    }
    
    // MARK: - Private
}
