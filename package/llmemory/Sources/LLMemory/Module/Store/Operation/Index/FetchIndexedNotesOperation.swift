//
//  FetchIndexedNotesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchIndexedNotesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [IndexedNote] {
        try Row.fetchAll(db, sql: "SELECT id, title, summary, priority, content_hash FROM notes")
            .map { row in
                IndexedNote(
                    id: row["id"],
                    title: row["title"],
                    summary: row["summary"],
                    priority: row["priority"],
                    contentHash: row["content_hash"]
                )
            }
    }
    
    // MARK: - Private
}
