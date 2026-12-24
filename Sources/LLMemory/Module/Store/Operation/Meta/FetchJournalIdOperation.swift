//
//  FetchJournalIdOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// The id of the journal whose transaction was committed last.
struct FetchJournalIdOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> String? {
        try String.fetchOne(db, sql: "SELECT value FROM meta WHERE key = ?", arguments: [JournalKey.id])
    }
    
    // MARK: - Private
}
