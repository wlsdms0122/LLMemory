//
//  UpsertReadingCostOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import SQLiteKit

struct UpsertReadingCostOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = ReadingCostRow
    
    let cost: ReadingCostRow
    
    // MARK: - Initializer
    init(_ cost: ReadingCostRow) {
        self.cost = cost
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO note_reading_costs (note_id, words, openings, set_at)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(note_id) DO UPDATE SET
              words = excluded.words,
              openings = excluded.openings,
              set_at = excluded.set_at
            """, arguments: [cost.noteId, cost.words, cost.openings, cost.setAt])
    }
    
    // MARK: - Private
}
