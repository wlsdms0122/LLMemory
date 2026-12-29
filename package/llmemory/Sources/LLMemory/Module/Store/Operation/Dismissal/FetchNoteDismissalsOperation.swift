//
//  FetchNoteDismissalsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchNoteDismissalsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [Dismissal] {
        try Row.fetchAll(db, sql: """
            SELECT note_id, kind, finding, dismiss_count, word_count, section_count, reason, last_dismissed_at
            FROM candidate_dismissals WHERE \(Policy.present("note_id"))
            """).map { row in
            Dismissal(
                subject: row["note_id"],
                kind: row["kind"],
                finding: row["finding"],
                dismissCount: row["dismiss_count"] as Int? ?? 1,
                wordCount: row["word_count"],
                sectionCount: row["section_count"],
                reason: row["reason"] as String?,
                dismissedAt: row["last_dismissed_at"]
            )
        }
    }
    
    // MARK: - Private
}
