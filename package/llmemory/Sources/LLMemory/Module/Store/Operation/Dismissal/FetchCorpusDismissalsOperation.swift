//
//  FetchCorpusDismissalsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchCorpusDismissalsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    /// A GLOB pattern over `kind`.
    let kindPattern: String
    
    // MARK: - Initializer
    init(kindPattern: String) {
        self.kindPattern = kindPattern
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [Dismissal] {
        try Row.fetchAll(db, sql: """
            SELECT target_key, kind, finding, dismiss_count, generation
            FROM corpus_dismissals WHERE kind GLOB ?
            """, arguments: [kindPattern]).map { row in
            Dismissal(
                subject: row["target_key"],
                kind: row["kind"],
                finding: row["finding"],
                dismissCount: row["dismiss_count"] as Int? ?? 1,
                wordCount: 0,
                sectionCount: 0,
                generation: row["generation"] as Int? ?? 0
            )
        }
    }
    
    // MARK: - Private
}
