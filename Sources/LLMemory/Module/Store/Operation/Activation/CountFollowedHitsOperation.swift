//
//  CountFollowedHitsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

/// A window's hits of one kind, and how many of those notes were later hit by `command` in the same window.
struct CountFollowedHitsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (Int, SurfaceKind, String)
    let windowId: Int
    let kind: SurfaceKind
    let command: String
    
    // MARK: - Initializer
    init(windowId: Int, kind: SurfaceKind, followedBy command: String) {
        self.windowId = windowId
        self.kind = kind
        self.command = command
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> (total: Int, followed: Int) {
        let row = try Row.fetchOne(db, sql: """
            SELECT COUNT(*) AS total,
                   COALESCE(SUM(EXISTS (
                     SELECT 1 FROM retrieval_hits g
                     WHERE g.window_id = h.window_id AND g.note_id = h.note_id
                       AND g.cmd = ? AND g.surfaced_at >= h.surfaced_at
                   )), 0) AS followed
            FROM retrieval_hits h
            WHERE h.window_id = ? AND h.surface_kind = ? AND h.cmd != ?
            """, arguments: [command, windowId, kind.rawValue, command])
        
        return (row?["total"] ?? 0, row?["followed"] ?? 0)
    }
    
    // MARK: - Private
}
