//
//  FetchActivationStatsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import SQLiteKit

/// Counts the windows that ended at or after a time, and the notes their answers had.
struct FetchActivationStatsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Int
    
    let endedFrom: Int
    
    // MARK: - Initializer
    init(endedFrom: Int) {
        self.endedFrom = endedFrom
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> ActivationStats {
        let windows = try Row.fetchOne(
            db,
            sql: "SELECT COUNT(*) AS total, COUNT(label) AS labeled FROM activity_windows WHERE ended_at >= ?",
            arguments: [endedFrom]
        )
        // Grouped by the id's first label in SQL, so that what is read back follows the number of branches and not the
        // length of the record. The branch expression is shared rather than spelled out here.
        let byPrefix = try Row.fetchAll(db, sql: """
            SELECT \(NoteAddress.branchSQL(column: "note_id")) AS prefix,
                   COUNT(*) AS surfaced,
                   COUNT(used_signal) AS used
            FROM (
              SELECT COALESCE(n.note_id, n.last_id, n.recorded_id) AS note_id, n.used_signal
              FROM retrieval_notes n
              JOIN retrievals r ON r.id = n.retrieval_id
              JOIN activity_windows w ON w.id = r.window_id
              WHERE w.ended_at >= ? AND n.role != ?
            )
            GROUP BY prefix ORDER BY surfaced DESC, prefix
            """, arguments: [endedFrom, RetrievalNoteRole.anchor.rawValue])
            .map { row in ActivationStats.PrefixRow(prefix: row["prefix"], surfaced: row["surfaced"], used: row["used"]) }
        
        return ActivationStats(
            windows: windows?["total"] ?? 0,
            labeledWindows: windows?["labeled"] ?? 0,
            surfaced: byPrefix.reduce(0) { sum, row in sum + row.surfaced },
            used: byPrefix.reduce(0) { sum, row in sum + row.used },
            byPrefix: byPrefix
        )
    }
    
    // MARK: - Private
}
