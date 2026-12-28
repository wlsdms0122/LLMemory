//
//  ClearIndexOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Empties what a rebuild projects again from the files.
struct ClearIndexOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        // Whatever is in it, with an entry or without.
        try db.execute(sql: "DELETE FROM notes_fts")
        try db.execute(sql: "DELETE FROM notes")
        try db.execute(sql: "DELETE FROM tags")
        try db.execute(
            sql: "DELETE FROM note_links WHERE kind = ?",
            arguments: [LinkKind.reference.rawValue]
        )
    }
    
    // MARK: - Private
}
