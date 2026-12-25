//
//  FetchAskedTextsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// The texts asked under a label at or after `since`, the last first, and only those before the retrieval `beforeId` when
/// it is given. An expression of the index is no text.
struct FetchAskedTextsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, Int, Int?)
    let label: String
    let since: Int
    let beforeId: Int?
    
    // MARK: - Initializer
    init(label: String, since: Int, beforeId: Int? = nil) {
        self.label = label
        self.since = since
        self.beforeId = beforeId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try String.fetchAll(db, sql: """
            SELECT r.text FROM retrievals r JOIN activity_windows w ON w.id = r.window_id
            WHERE w.label = ? AND r.at >= ? AND r.is_expression = 0 AND r.text IS NOT NULL AND r.id < COALESCE(?, r.id + 1)
            ORDER BY r.id DESC
            """, arguments: [label, since, beforeId])
    }
    
    // MARK: - Private
}
