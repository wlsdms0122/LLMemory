//
//  FetchReadingCostsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import SQLiteKit

/// Reading costs by note id: all of them, or one note's. One of a note whose file is away is among them only when
/// `includesAway` asks.
struct FetchReadingCostsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String?, Bool)
    
    let noteId: String?
    let includesAway: Bool
    
    // MARK: - Initializer
    init(noteId: String? = nil, includesAway: Bool = false) {
        self.noteId = noteId
        self.includesAway = includesAway
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [ReadingCostRow] {
        var conditions: [String] = []
        
        if noteId != nil { conditions.append("note_id = ?") }
        if !includesAway { conditions.append(Policy.present("note_id")) }
        
        let filter = conditions.isEmpty ? "" : "WHERE \(conditions.joined(separator: " AND "))"
        
        return try Row.fetchAll(db, sql: """
            SELECT note_id, words, openings, set_at
            FROM note_reading_costs \(filter)
            ORDER BY note_id
            """, arguments: Arguments([noteId].compactMap { id in id })).map { row in
            ReadingCostRow(
                noteId: row["note_id"],
                words: row["words"],
                openings: row["openings"],
                setAt: row["set_at"]
            )
        }
    }
    
    // MARK: - Private
}
