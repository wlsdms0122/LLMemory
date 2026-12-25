//
//  FetchLatestHitIdOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The last place a note has in an answer at or after `since`, in the windows with this label when there is one.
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
            SELECT n.id
            FROM retrieval_notes n
            JOIN retrievals r ON r.id = n.retrieval_id
            JOIN activity_windows w ON w.id = r.window_id
            WHERE n.note_id = ? AND n.role != ? AND r.at >= ? AND w.label IS COALESCE(?, w.label)
            ORDER BY r.at DESC, n.id DESC LIMIT 1
            """, arguments: [noteId, RetrievalNoteRole.anchor.rawValue, since, label])
    }
    
    // MARK: - Private
}
