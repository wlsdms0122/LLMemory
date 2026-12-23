//
//  FetchActivityWindowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

struct FetchActivityWindowsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Int
    let afterId: Int
    
    // MARK: - Initializer
    init(afterId: Int) {
        self.afterId = afterId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [ActivityWindow] {
        try Row.fetchAll(
            db,
            sql: "SELECT id, started_at, ended_at FROM activity_windows WHERE id > ? ORDER BY id",
            arguments: [afterId]
        )
            .map { row in ActivityWindow(id: row["id"], startedAt: row["started_at"], endedAt: row["ended_at"]) }
    }
    
    // MARK: - Private
}
