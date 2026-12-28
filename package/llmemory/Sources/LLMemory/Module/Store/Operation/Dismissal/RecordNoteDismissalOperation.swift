//
//  RecordNoteDismissalOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct RecordNoteDismissalOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String, String?, Int)
    let noteId: String
    let kind: String
    let finding: String
    let reason: String?
    let now: Int
    
    // MARK: - Initializer
    init(noteId: String, kind: String, finding: String, reason: String?, now: Int) {
        self.noteId = noteId
        self.kind = kind
        self.finding = finding
        self.reason = reason
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        let shape = try Row.fetchOne(
            db,
            sql: "SELECT word_count, section_count FROM notes WHERE id = ?",
            arguments: [noteId]
        )
        let wordCount = (shape?["word_count"] as Int?) ?? 0
        let sectionCount = (shape?["section_count"] as Int?) ?? 0
        let generation = try FetchCandidateGenerationOperation().execute(db)
        
        try db.execute(sql: """
            INSERT INTO candidate_dismissals
                (note_id, kind, finding, dismiss_count, word_count, section_count, generation, reason, last_dismissed_at)
            VALUES (?, ?, ?, 1, ?, ?, ?, ?, ?)
            ON CONFLICT(note_id, kind, finding) DO UPDATE SET
                dismiss_count = dismiss_count + 1,
                word_count = excluded.word_count,
                section_count = excluded.section_count,
                generation = excluded.generation,
                reason = excluded.reason,
                last_dismissed_at = excluded.last_dismissed_at
            """, arguments: [noteId, kind, finding, wordCount, sectionCount, generation, reason, now])
    }
    
    // MARK: - Private
}
