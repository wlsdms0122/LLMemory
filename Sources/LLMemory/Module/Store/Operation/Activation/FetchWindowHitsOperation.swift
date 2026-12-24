//
//  FetchWindowHitsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// The notes one command touched in the windows that ended in a span of time, by when the window ended. What was touched
/// of a note that has ended since is left out, for its id may be another's by now.
struct FetchWindowHitsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, Int, Int)
    
    let command: String
    let endedFrom: Int
    let endedBefore: Int
    
    // MARK: - Initializer
    init(command: String, endedFrom: Int, endedBefore: Int) {
        self.command = command
        self.endedFrom = endedFrom
        self.endedBefore = endedBefore
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [WindowHits] {
        let rows = try Row.fetchAll(db, sql: """
            SELECT DISTINCT w.id, w.ended_at, h.note_id
            FROM activity_windows w JOIN retrieval_hits h ON h.window_id = w.id
            WHERE w.ended_at >= ? AND w.ended_at < ? AND h.cmd = ? AND h.note_ended = 0
            ORDER BY w.ended_at, w.id, h.note_id
            """, arguments: [endedFrom, endedBefore, command])
        
        return rows.reduce(into: []) { windows, row in
            let id: Int = row["id"]
            
            if windows.last?.windowId != id {
                windows.append(WindowHits(windowId: id, endedAt: row["ended_at"], noteIds: []))
            }
            windows[windows.count - 1].noteIds.append(row["note_id"])
        }
    }
    
    // MARK: - Private
}
