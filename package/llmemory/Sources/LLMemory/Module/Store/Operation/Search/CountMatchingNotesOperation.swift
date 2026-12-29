//
//  CountMatchingNotesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct CountMatchingNotesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = FTSMatch
    let match: FTSMatch
    
    // MARK: - Initializer
    init(match: FTSMatch) {
        self.match = match
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        guard let query = match.query else { return 0 }
        
        return try Int.fetchOne(db, sql: """
            SELECT COUNT(DISTINCT n.id) FROM (\(query.sql)) f
             JOIN note_entries e ON e.id = f.entry
             JOIN notes n ON n.id = e.note_id
             WHERE \(Policy.surface())
            """, arguments: Arguments(query.arguments)) ?? 0
    }
    
    // MARK: - Private
}
