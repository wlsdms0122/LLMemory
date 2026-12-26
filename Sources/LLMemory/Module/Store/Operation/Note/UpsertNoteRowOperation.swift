//
//  UpsertNoteRowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Writes the catalog row of a note that has its identity. One that was never used gets its usage row with it.
struct UpsertNoteRowOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = NoteRow
    let note: NoteRow
    
    // MARK: - Initializer
    init(note: NoteRow) {
        self.note = note
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO notes (id, title, summary, priority,
                               stale, template, locked, seed,
                               word_count, section_count, content_hash)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              title=excluded.title, summary=excluded.summary,
              priority=excluded.priority,
              stale=excluded.stale,
              template=excluded.template, locked=excluded.locked,
              seed=excluded.seed,
              word_count=excluded.word_count,
              section_count=excluded.section_count,
              content_hash=excluded.content_hash
            """, arguments: [
                note.id, note.title, note.summary, note.priority,
                note.stale ? 1 : 0, note.template, note.locked ? 1 : 0, note.seed ? 1 : 0,
                note.wordCount, note.sectionCount, note.contentHash
            ])
        try db.execute(sql: "INSERT OR IGNORE INTO note_usage (note_id) VALUES (?)", arguments: [note.id])
    }
    
    // MARK: - Private
}
