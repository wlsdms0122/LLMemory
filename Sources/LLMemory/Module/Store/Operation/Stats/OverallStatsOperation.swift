//
//  OverallStatsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct OverallStatsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Int
    
    /// The activity windows that ended before it are not counted.
    let endedFrom: Int
    
    // MARK: - Initializer
    init(endedFrom: Int) {
        self.endedFrom = endedFrom
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> OverallStats {
        let total = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM notes") ?? 0
        let stale = try Int.fetchOne(
            db,
            sql: "SELECT COUNT(*) FROM notes WHERE \(Policy.stale(""))"
        ) ?? 0
        let tree = try FetchTreeOperation().execute(db)
        let hitRow = try Row.fetchExisting(db, sql: """
            SELECT COALESCE(SUM(CASE WHEN COALESCE(u.hit_count, 0) > 0 THEN 1 ELSE 0 END), 0) AS nz,
                   COALESCE(SUM(CASE WHEN COALESCE(u.hit_count, 0) = 0 THEN 1 ELSE 0 END), 0) AS z,
                   COALESCE(AVG(COALESCE(u.hit_count, 0)), 0) AS avg,
                   COALESCE(MAX(COALESCE(u.hit_count, 0)), 0) AS mx
            FROM notes n LEFT JOIN note_usage u ON u.note_id = n.id
            """)
        let sizeRow = try Row.fetchExisting(db, sql: """
            SELECT COALESCE(AVG(word_count), 0) AS aw,
                   COALESCE(MAX(word_count), 0) AS mw,
                   COALESCE(AVG(section_count), 0) AS as_
            FROM notes
            """)
        
        return OverallStats(
            total: total,
            stale: stale,
            tree: tree,
            hitNonZero: hitRow["nz"] as Int? ?? 0,
            hitZero: hitRow["z"] as Int? ?? 0,
            averageHits: round((hitRow["avg"] as Double? ?? 0) * 100) / 100,
            hitMax: hitRow["mx"] as Int? ?? 0,
            averageWords: round((sizeRow["aw"] as Double? ?? 0) * 10) / 10,
            maxWords: sizeRow["mw"] as Int? ?? 0,
            averageSections: round((sizeRow["as_"] as Double? ?? 0) * 10) / 10,
            activation: try FetchActivationStatsOperation(endedFrom: endedFrom).execute(db)
        )
    }
    
    // MARK: - Private
}
