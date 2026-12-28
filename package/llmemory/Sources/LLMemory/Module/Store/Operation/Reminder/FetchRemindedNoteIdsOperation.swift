//
//  FetchRemindedNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

/// The ids of the notes a session was given at or after `since`.
struct FetchRemindedNoteIdsOperation: StoreReadOperation {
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
        Set(
            try String.fetchAll(
                db,
                sql: "SELECT recorded_id FROM reminders WHERE label = ? AND at >= ?",
                arguments: [label, since]
            )
        )
    }
    
    // MARK: - Private
}
