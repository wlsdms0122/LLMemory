//
//  FetchWindowHitsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// The notes with a role in the windows that ended in a span of time, by when the window ended, under the ids they have
/// now. A note that has ended since is left out.
struct FetchWindowHitsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (RetrievalNoteRole, Int, Int)
    
    let role: RetrievalNoteRole
    let endedFrom: Int
    let endedBefore: Int
    
    // MARK: - Initializer
    init(role: RetrievalNoteRole, endedFrom: Int, endedBefore: Int) {
        self.role = role
        self.endedFrom = endedFrom
        self.endedBefore = endedBefore
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [WindowHits] {
        let rows = try Row.fetchAll(db, sql: """
            SELECT DISTINCT w.id, w.ended_at, n.note_id
            FROM activity_windows w
            JOIN retrievals r ON r.window_id = w.id
            JOIN retrieval_notes n ON n.retrieval_id = r.id
            WHERE w.ended_at >= ? AND w.ended_at < ? AND n.role = ? AND n.note_id IS NOT NULL
            ORDER BY w.ended_at, w.id, n.note_id
            """, arguments: [endedFrom, endedBefore, role.rawValue])
        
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
