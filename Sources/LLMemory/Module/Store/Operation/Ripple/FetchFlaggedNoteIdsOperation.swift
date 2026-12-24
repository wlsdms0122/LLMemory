//
//  FetchFlaggedNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The notes whose flag of one kind is still unresolved.
struct FetchFlaggedNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let flag: String
    
    // MARK: - Initializer
    init(flag: String) {
        self.flag = flag
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try String.fetchAll(db, sql: """
            SELECT note_id FROM ripple_flags WHERE flag = ? AND resolved_at IS NULL AND \(Policy.present("note_id")) ORDER BY note_id
            """, arguments: [flag])
    }
    
    // MARK: - Private
}
