//
//  FetchCorpusDismissalsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchCorpusDismissalsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [Dismissal] {
        try Row.fetchAll(db, sql: """
            SELECT target_key, kind, finding, dismiss_count, reason, last_dismissed_at
            FROM corpus_dismissals
            """).map { row in
            Dismissal(
                subject: row["target_key"],
                kind: row["kind"],
                finding: row["finding"],
                dismissCount: row["dismiss_count"] as Int? ?? 1,
                wordCount: nil,
                sectionCount: nil,
                reason: row["reason"] as String?,
                dismissedAt: row["last_dismissed_at"]
            )
        }
    }
    
    // MARK: - Private
}
