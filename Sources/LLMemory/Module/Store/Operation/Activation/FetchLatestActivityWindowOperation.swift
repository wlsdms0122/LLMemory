//
//  FetchLatestActivityWindowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The window with this label that ended last. No label asks among the windows that have none.
struct FetchLatestActivityWindowOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String?
    let label: String?
    
    // MARK: - Initializer
    init(label: String?) {
        self.label = label
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> ActivityWindow? {
        try Row.fetchOne(db, sql: """
            SELECT id, started_at, ended_at FROM activity_windows WHERE label IS ?
            ORDER BY ended_at DESC LIMIT 1
            """, arguments: [label])
            .map { row in ActivityWindow(id: row["id"], startedAt: row["started_at"], endedAt: row["ended_at"]) }
    }
    
    // MARK: - Private
}
