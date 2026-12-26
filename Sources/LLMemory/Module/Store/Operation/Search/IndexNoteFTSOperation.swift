//
//  IndexNoteFTSOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Writes the search rows of a note that has none: its head, and right after it a row for each section.
struct IndexNoteFTSOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String?, String, [(path: String, text: String)])
    let noteId: String
    let title: String
    let summary: String?
    let body: String
    let sections: [(path: String, text: String)]

    // MARK: - Initializer
    init(noteId: String, title: String, summary: String?, body: String, sections: [(path: String, text: String)]) {
        self.noteId = noteId
        self.title = title
        self.summary = summary
        self.body = body
        self.sections = sections
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        let enrich = try FetchNoteEnrichTextOperation(noteId: noteId).execute(db)

        try db.execute(sql: """
            INSERT INTO notes_fts (id, section, title, summary, body, enrich)
            VALUES (?, '', ?, ?, ?, ?)
            """, arguments: [noteId, title, summary, body.trimmingTrailingNewlines(), enrich])

        for section in sections {
            try db.execute(sql: """
                INSERT INTO notes_fts (id, section, title, summary, body, enrich)
                VALUES (?, ?, '', '', ?, '')
                """, arguments: [noteId, section.path, section.text])
        }
    }

    // MARK: - Private
}
