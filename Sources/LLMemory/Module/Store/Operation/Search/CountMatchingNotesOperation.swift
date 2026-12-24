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
        guard let expression = match.expression else { return 0 }
        
        return try Int.fetchOne(db, sql: """
            SELECT COUNT(DISTINCT f.id) FROM notes_fts f JOIN notes n ON n.id = f.id
            WHERE notes_fts MATCH ? AND \(Policy.surface())
            """, arguments: [expression]) ?? 0
    }
    
    // MARK: - Private
}
