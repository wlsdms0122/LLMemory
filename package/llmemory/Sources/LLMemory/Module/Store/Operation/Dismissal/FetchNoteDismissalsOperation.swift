//
//  FetchNoteDismissalsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchNoteDismissalsOperation: StoreReadOperation {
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
            SELECT note_id, kind, finding, dismiss_count, word_count, section_count, generation
            FROM candidate_dismissals WHERE kind GLOB ? AND \(Policy.present("note_id"))
            """, arguments: [kindPattern]).map { row in
            Dismissal(
                subject: row["note_id"],
                kind: row["kind"],
                finding: row["finding"],
                dismissCount: row["dismiss_count"] as Int? ?? 1,
                wordCount: row["word_count"] as Int? ?? 0,
                sectionCount: row["section_count"] as Int? ?? 0,
                generation: row["generation"] as Int? ?? 0
            )
        }
    }
    
    // MARK: - Private
}
