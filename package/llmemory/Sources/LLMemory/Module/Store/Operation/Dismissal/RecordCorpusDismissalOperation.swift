//
//  RecordCorpusDismissalOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct RecordCorpusDismissalOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String, String?, Int)
    let targetKey: String
    let kind: String
    let finding: String
    let reason: String?
    let now: Int
    
    // MARK: - Initializer
    init(targetKey: String, kind: String, finding: String, reason: String?, now: Int) {
        self.targetKey = targetKey
        self.kind = kind
        self.finding = finding
        self.reason = reason
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        let generation = try FetchCandidateGenerationOperation().execute(db)
        
        try db.execute(sql: """
            INSERT INTO corpus_dismissals
                (target_key, kind, finding, dismiss_count, generation, reason, last_dismissed_at)
            VALUES (?, ?, ?, 1, ?, ?, ?)
            ON CONFLICT(target_key, kind, finding) DO UPDATE SET
                dismiss_count = dismiss_count + 1,
                generation = excluded.generation,
                reason = excluded.reason,
                last_dismissed_at = excluded.last_dismissed_at
            """, arguments: [targetKey, kind, finding, generation, reason, now])
    }
    
    // MARK: - Private
}
