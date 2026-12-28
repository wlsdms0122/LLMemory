//
//  SearchBM25NeighborRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// The notes that match an expression with a score of at most `ceiling`, the best first. A better match has a lower score.
struct SearchBM25NeighborRowsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, String, Double, Int)
    let matchExpression: String
    let excludeId: String
    let ceiling: Double
    let limit: Int
    
    // MARK: - Initializer
    init(matchExpression: String, excludeId: String, ceiling: Double, limit: Int) {
        self.matchExpression = matchExpression
        self.excludeId = excludeId
        self.ceiling = ceiling
        self.limit = limit
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [(id: String, score: Double)] {
        // Told by its score first, a row that is out costs no reading of the note it is of.
        try Row.fetchAll(db, sql: """
            SELECT n.id AS id, MIN(rank) AS s
            FROM notes_fts f JOIN note_entries e ON e.id = f.rowid JOIN notes n ON n.id = e.note_id
            WHERE notes_fts MATCH ? AND rank <= ? AND n.id != ? AND \(Policy.all(Policy.surface(), Policy.notEager()))
            GROUP BY n.id
            ORDER BY s, n.id LIMIT ?
            """, arguments: [matchExpression, ceiling, excludeId, limit]).map { row in
            (id: row["id"] as String, score: row["s"] as Double? ?? 0)
        }
    }
    
    // MARK: - Private
}
