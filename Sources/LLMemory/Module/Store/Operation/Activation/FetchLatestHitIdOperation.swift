//
//  FetchLatestHitIdOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// A note's last hit at or after `since`, in the windows with this label when there is one.
struct FetchLatestHitIdOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, Int, String?)
    let noteId: String
    let since: Int
    let label: String?
    
    // MARK: - Initializer
    init(noteId: String, since: Int, label: String? = nil) {
        self.noteId = noteId
        self.since = since
        self.label = label
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int? {
        try Int.fetchOne(db, sql: """
            SELECT h.id FROM retrieval_hits h
            JOIN activity_windows w ON w.id = h.window_id
            WHERE h.note_id = ? AND h.surfaced_at >= ? AND w.label IS COALESCE(?, w.label)
            ORDER BY h.surfaced_at DESC LIMIT 1
            """, arguments: [noteId, since, label])
    }
    
    // MARK: - Private
}
