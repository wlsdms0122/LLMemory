//
//  FetchEntityChainsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// Each note with the one before it, by id, that names the same entity, among fresh notes that are neither locked nor held
/// to a template. The pairs lead from every note of an entity to every other.
struct FetchEntityChainsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [(String, String)] {
        try Row.fetchAll(db, sql: """
            SELECT a, b FROM (
              SELECT LAG(e.note_id) OVER (PARTITION BY e.entity ORDER BY e.note_id) AS a, e.note_id AS b
              FROM note_entities e JOIN notes n ON n.id = e.note_id
              WHERE \(Policy.all(Policy.surface(), Policy.forgetExempt()))
            ) WHERE a IS NOT NULL
            """)
            .map { row in (row["a"], row["b"]) }
    }
    
    // MARK: - Private
}
