//
//  FetchLintDismissalsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLite

struct FetchLintDismissalsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never

    // MARK: - Initializer
    init() { }

    // MARK: - Public
    func execute(_ db: Database) throws -> [DismissalKey: Dismissal] {
        var dismissals: [DismissalKey: Dismissal] = [:]
        let noteRows = try Row.fetchAll(db, sql: """
            SELECT note_id, kind, dismiss_count, word_count, section_count, generation
            FROM candidate_dismissals WHERE kind LIKE ?
            """, arguments: [LintDismissalKind.prefix + "%"])
        
        for row in noteRows {
            let kind: String = row["kind"]
            
            guard LintDismissalKind(rawValue: kind) != nil else { continue }
            
            dismissals[DismissalKey(target: .note(row["note_id"]), kind: kind)] = Dismissal(
                kind: kind,
                dismissCount: row["dismiss_count"] as Int? ?? 1,
                wordCount: row["word_count"] as Int? ?? 0,
                sectionCount: row["section_count"] as Int? ?? 0,
                generation: row["generation"] as Int? ?? 0
            )
        }
        
        let corpusRows = try Row.fetchAll(db, sql: """
            SELECT target_key, kind, dismiss_count, generation
            FROM corpus_dismissals WHERE kind LIKE ?
            """, arguments: [LintDismissalKind.prefix + "%"])
        
        for row in corpusRows {
            let kind: String = row["kind"]
            
            guard LintDismissalKind(rawValue: kind) != nil else { continue }
            
            dismissals[DismissalKey(target: .corpus(row["target_key"]), kind: kind)] = Dismissal(
                kind: kind,
                dismissCount: row["dismiss_count"] as Int? ?? 1,
                wordCount: 0,
                sectionCount: 0,
                generation: row["generation"] as Int? ?? 0
            )
        }
        
        return dismissals
    }

    // MARK: - Private
}
