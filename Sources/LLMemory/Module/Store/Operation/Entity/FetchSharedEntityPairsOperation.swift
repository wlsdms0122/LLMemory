//
//  FetchSharedEntityPairsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// Each two notes that name the same entity, among fresh notes that are neither locked nor held to a template.
struct FetchSharedEntityPairsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [(String, String)] {
        try Row.fetchAll(db, sql: """
            SELECT e1.note_id AS a, e2.note_id AS b
            FROM note_entities e1 JOIN note_entities e2
              ON e1.entity = e2.entity AND e1.note_id < e2.note_id
            JOIN notes na ON na.id = e1.note_id
            JOIN notes nb ON nb.id = e2.note_id
            WHERE \(Policy.all(Policy.surface("na"), Policy.forgetExempt("na")))
              AND \(Policy.all(Policy.surface("nb"), Policy.forgetExempt("nb")))
            GROUP BY e1.note_id, e2.note_id
            """)
            .map { row in (row["a"], row["b"]) }
    }
    
    // MARK: - Private
}
