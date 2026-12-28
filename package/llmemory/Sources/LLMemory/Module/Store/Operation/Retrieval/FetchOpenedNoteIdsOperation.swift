//
//  FetchOpenedNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// The ids that notes were opened by under a label at or after `since`, whatever ids the notes have now.
struct FetchOpenedNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, Int)
    let label: String
    let since: Int
    
    // MARK: - Initializer
    init(label: String, since: Int) {
        self.label = label
        self.since = since
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Set<String> {
        Set(try String.fetchAll(db, sql: """
            SELECT DISTINCT n.recorded_id
            FROM retrievals r
            JOIN activity_windows w ON w.id = r.window_id
            JOIN retrieval_notes n ON n.retrieval_id = r.id
            WHERE w.label = ? AND r.at >= ? AND n.role = ?
            """, arguments: [label, since, RetrievalNoteRole.opened.rawValue]))
    }
    
    // MARK: - Private
}
